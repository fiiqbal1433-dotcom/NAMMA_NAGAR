#!/usr/bin/env python3
"""Chapter 1 synthetic basin predictor. Uses CPU OpenVINO only when actually available."""
import argparse, json, os, time, pathlib, tempfile
import numpy as np

AREA=172.0*80.0
PLANS=np.array([[1.0,7500.,300.,18.],[1.0,10500.,380.,18.],[1.0,13500.,420.,18.]],dtype=np.float32)
STRESS=PLANS.copy()
STRESS[:,0]=1.4
MODERATE=PLANS.copy(); MODERATE[:,0]=1.2
SCENARIOS=np.concatenate([PLANS,MODERATE,STRESS],axis=0)
LO=np.array([0.55,4500.,180.,8.],dtype=np.float32)
HI=np.array([1.65,18000.,540.,40.],dtype=np.float32)

def smooth(x):
    x=np.clip(x,0,1)
    return x*x*(3-2*x)

def simulate(rows,dt=0.1):
    rows=np.asarray(rows,dtype=np.float64)
    scale,cap,flow,outlet=rows.T
    # Same 2 m map integrals as the installed district. Link and inlet capacities
    # are in m3 per compressed simulation second. Baseline assumes three repairs.
    share=np.array([.52937125435708,.07807864949417,.39255009614875])
    loss=np.array([20.,14.,24.])*dt*share
    v=np.zeros((len(rows),3))
    b=np.zeros(len(rows)); peak=np.zeros(len(rows))
    total=np.zeros(len(rows)); discharged=np.zeros(len(rows))
    screen=np.zeros(len(rows))
    for i in range(round(42.0/dt)):
        t=(i+0.5)*dt
        intensity=smooth(t/8.) if t<8 else 1. if t<30 else 1.-smooth((t-30)/12.)
        incoming=510.*scale*intensity*dt
        total+=incoming
        v+=incoming[:,None]*share
        natural=np.minimum(v,loss)
        v-=natural; discharged+=natural.sum(axis=1)
        head=v/(share*AREA)+[0.,.025,.065]
        for a,c in ((0,1),(1,2)):
            q=np.clip((head[:,a]-head[:,c])*220*dt,-v[:,c]*.22,v[:,a]*.22)
            v[:,a]-=q; v[:,c]+=q
        controlled=np.minimum(b,outlet*dt); b-=controlled; discharged+=controlled
        spill=np.minimum(np.maximum(0,b-cap*.95),90.*dt); b-=spill; discharged+=spill
        capacity=np.broadcast_to(480.*dt*share,v.shape).copy()
        capacity[:,0]*=1.-np.minimum(.28,total*.000018)
        offered=np.minimum(v,capacity)
        demand=offered.sum(axis=1)
        moved=np.minimum(demand,np.minimum(np.minimum(flow,420*(1-screen))*dt,np.maximum(0,cap-b)))
        screen=np.minimum(.045,screen+moved*.000003)
        v-=offered*(moved/np.maximum(demand,1e-12))[:,None]
        b+=moved
        peak=np.maximum(peak,v.sum(axis=1)/AREA)
    assert np.min(v)>=-1e-8 and np.min(b)>=-1e-8 and np.max(b-cap)<1e-7
    assert np.max(np.abs(total-v.sum(axis=1)-b-discharged))<1e-6
    return peak.astype(np.float32)

def norm(rows):
    return (rows-LO)/(HI-LO)*2.-1.

def train():
    rng=np.random.default_rng(20261210)
    rows=rng.uniform(LO,HI,(3200,4)).astype(np.float32)
    held=rng.uniform(LO,HI,(700,4)).astype(np.float32)
    x=norm(rows)
    # Small learned regressor: fixed nonlinear hidden features, fitted output weights.
    w=rng.normal(0,1.5,(4,192)).astype(np.float32)
    bias=rng.uniform(-2,2,192).astype(np.float32)
    def features(xx):
        return np.maximum(0,xx@w+bias)
    f=features(x)
    target=simulate(rows)
    design=np.column_stack([f,np.ones(len(f))]).astype(np.float64)
    ridge=np.eye(design.shape[1])*0.015; ridge[-1,-1]=0
    coef=np.linalg.solve(design.T@design+ridge,design.T@target).astype(np.float32)
    pred=np.maximum(0,features(norm(held))@coef[:-1]+coef[-1])
    mae=float(np.mean(np.abs(pred-simulate(held))))
    ref=simulate(SCENARIOS)
    plan_pred=np.maximum(0,features(norm(SCENARIOS))@coef[:-1]+coef[-1])
    return w,bias,coef,mae,ref,plan_pred

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--output",required=True)
    parser.add_argument("--reference-only",action="store_true")
    parser.add_argument("--device",default="CPU")
    args=parser.parse_args()
    result={"status":"unavailable","model_name":"NammaLinkedBasinV2","training_count":3200,"holdout_count":700,"warmups":5,"measured_calls":40,"training_data":"synthetic linked drainage simulation, three repairs, no reactive intervention"}
    try:
        w,bias,coef,mae,ref,plan_pred=train()
        result.update(reference_peaks_m=ref[:3].tolist(),mae_m=mae,
                      reference_moderate_peaks_m=ref[3:6].tolist(),reference_stress_peaks_m=ref[6:].tolist(),
                      reference_model_predictions=plan_pred[:3].tolist(),
                      reference_model_moderate_predictions=plan_pred[3:6].tolist(),reference_model_stress_predictions=plan_pred[6:].tolist())
        if args.reference_only:
            result["status"]="reference-only"
        else:
            import openvino as ov
            from openvino import opset8 as ops
            x=ops.parameter([9,4],np.float32,name="normalized_basin_features")
            h=ops.relu(ops.add(ops.matmul(x,ops.constant(w),False,False),ops.constant(bias)))
            y=ops.relu(ops.add(ops.matmul(h,ops.constant(coef[:-1,None]),False,False),
                             ops.constant(np.array([coef[-1]],np.float32))))
            model=ov.Model([y],[x],"NammaLinkedBasinV2")
            core=ov.Core()
            result["available_devices"]=list(core.available_devices)
            # Optimize the interactive plan prediction for low latency rather than throughput.
            compiled=core.compile_model(model,args.device,{"PERFORMANCE_HINT":"LATENCY"})
            actual_devices=list(compiled.get_property("EXECUTION_DEVICES"))
            # Report actual hardware when the plugin exposes it; never infer the CPU brand from a label.
            device_names={}
            for device in actual_devices:
                try:
                    device_names[device]=str(core.get_property(device,"FULL_DEVICE_NAME")).strip()
                except Exception:
                    pass
            result["execution_device_names"]=device_names
            request=compiled.create_infer_request()
            sample=norm(SCENARIOS).astype(np.float32)
            for _ in range(5):
                request.infer({0:sample})
            start=time.perf_counter()
            for _ in range(40):
                output=request.infer({0:sample})
            elapsed=(time.perf_counter()-start)*1000./40.
            prediction=np.asarray(next(iter(output.values()))).reshape(-1)
            if len(prediction)!=9 or not np.isfinite(prediction).all():
                raise RuntimeError("Unexpected output")
            if not np.allclose(prediction,plan_pred,atol=0.015):
                raise RuntimeError("OpenVINO output does not match reference")
            result.update(status="openvino",device=", ".join(actual_devices),requested_device=args.device,latency_ms=elapsed,
                          predictions=prediction[:3].tolist(),moderate_predictions_m=prediction[3:6].tolist(),stress_predictions_m=prediction[6:].tolist())
    except Exception as exc:
        result.update(status="unavailable",error=str(exc)[:250])
    out=pathlib.Path(args.output)
    out.parent.mkdir(parents=True,exist_ok=True)
    tmp=out.with_suffix(".tmp")
    tmp.write_text(json.dumps(result,indent=2),encoding="utf-8")
    os.replace(tmp,out)

if __name__=="__main__":
    main()
