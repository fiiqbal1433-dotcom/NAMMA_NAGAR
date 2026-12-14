extends RefCounted
## The 7 monsoon days (DOCUMENTATION/GAME_DESIGN.md section 5).
## rain: mm/hr forecast · budget: lakh added this morning · noise: how far reality strays from the AI's training rule.

const DAYS := [
	{"title": "Day 1 · First Rain", "rain": 45.0, "budget": 20.0, "noise": 0.04,
		"who": "Kavya, 12", "line": "Amma says the road by the lake fills up when it rains. Will I reach school tomorrow?",
		"goal": "Get Kavya to school dry. Try desilting drains on her route (the blue line)."},
	{"title": "Day 2 · Plastic Tide", "rain": 50.0, "budget": 10.0, "noise": 0.04,
		"who": "Meena Akka, shop owner", "line": "Every evening the market's plastic washes straight into the drains. My shop floor was wet last night.",
		"goal": "Clear the market's waste before the rain."},
	{"title": "Day 3 · Night Storm", "rain": 60.0, "budget": 10.0, "noise": 0.04,
		"who": "Raju, auto driver", "line": "The road by the lake was waist-deep at 11 pm. No auto could cross. That's a whole day's earnings gone.",
		"goal": "Keep the lake-side roads open."},
	{"title": "Day 4 · Budget Cut", "rain": 55.0, "budget": 6.0, "noise": 0.04, "budget_cut": true,
		"who": "Commissioner Rao", "line": "The council has halved your allowance. Sandbags are cheap. Use them.",
		"goal": "Quick fixes or long-term ones? Your call."},
	{"title": "Day 5 · Lake Overflow", "rain": 65.0, "budget": 10.0, "noise": 0.04, "lake_overflow": true,
		"who": "Meena Akka", "line": "They built over the lake's old channel. Now the water has nowhere to go but our street.",
		"goal": "Hold back the lake. Only permanent fixes really last."},
	{"title": "Day 6 · The AI Isn't Sure", "rain": 65.0, "budget": 10.0, "noise": 0.14, "low_confidence": true,
		"who": "Flood AI", "line": "Today's weather doesn't look like my training data. My forecast is less certain. Use it, but check it.",
		"goal": "Plan with a low-confidence forecast."},
	{"title": "Day 7 · Cloudburst", "rain": 80.0, "budget": 12.0, "noise": 0.05,
		"who": "Kavya", "line": "It's my exam today. Please let the road be open.",
		"goal": "Everything you've built is tested today."},
]

const ENDINGS := [
	{"min": 75.0, "title": "Namma Nagar Rises", "text": "Drains run clear, the lake has room to breathe, and Kavya walked to her exam on a dry road. Prevention worked."},
	{"min": 50.0, "title": "Holding On", "text": "The ward survived, just. Some streets still flood every storm. Next monsoon, start earlier and build for the long term."},
	{"min": -1.0, "title": "Drowned Ward", "text": "Quick fixes washed away with the water. Bengaluru's floods are a planning problem: try again, and invest before the rain."},
]


static func ending_for(score: float) -> Dictionary:
	for e in ENDINGS:
		if score >= e.min:
			return e
	return ENDINGS[-1]
