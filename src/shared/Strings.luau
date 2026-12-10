--!strict
-- Player-facing copy. English only. Wording lives here so a later
-- translation can replace this module without hunting through the faceplate.

local Strings = {}

Strings.HowToPlay = {
	{
		Title = "Your plan",
		Body = "Pick how hard to run in each part of the day.",
	},
	{
		Title = "The market",
		Body = "Prices can spike, and alarms can hit.",
	},
	{
		Title = "Your score",
		Body = "Fix alarms for free and beat your best day.",
	},
}

Strings.PlayerGuide = {
	"The faceplate stays up after you run the plan. H, or Walk the yard, puts it away so you can walk.",
	"Status is a word with a line under it. The color is extra.",
	"A cleared hour stays locked. The rest of the plan can still change.",
	"Alarms are free to fix. The supporter badge does not change megawatts, price, or profit.",
	"Advanced view shows the process graphic. It starts off.",
	"Settings can slow the motion and add a shape next to the status word.",
	"Show the notes plays the six steps again.",
}

Strings.Coach = {
	count = "Step %d of 6",
	waiting = "Waiting for: ",
	reviewed = "%d of 4 reviewed",
	skip = "Skip tutorial",
	finish = "Finish",
	steps = {
		{
			title = "Open Bidding to set today's plan.",
			body = "The grid wants to know how hard you will run. Coffee is on me. Window closes in %s.",
			wait = "Open Bidding",
		},
		{
			title = "Pick a load for each part of the day.",
			body = "Afternoon Peak is the day's best price, around $90/MWh. Max pays there. Off is allowed when power costs less than fuel.",
			wait = "reviewed",
		},
		{
			title = "All four set. Run this plan.",
			body = "That sends your offer and takes you back to the plant. Need to change it? Reopen Bidding until the window closes.",
			wait = "Run this plan",
		},
		{
			title = "Watch the hour clear.",
			body = "Each hour clears at the real-time price. Profit is price × MW, minus fuel. Watch it tick up. Everyone stares at it a bit.",
			wait = "Hour 1 clears",
		},
		{
			title = "Alarm. Pick a response.",
			body = "Hot restart is fast but can trip again. Investigate is slower and clean. Bypass is marked High risk. Protection trips exist for a reason.",
			wait = "Any response",
		},
		{
			title = "That is your grade.",
			body = "Beat your personal best and the rank climbs. No streaks, no timers, no pressure. Start the next day when you feel like it.",
			wait = "Finish",
		},
	},
}

Strings.Status = {
	tripped = "TRIPPED",
	trippedDetail = "0 MW · Hot restart is faster, investigating avoids a repeat trip",
	restarting = "RESTARTING",
	restartingDetail = "%d market hours at 0 MW",
	derated = "DERATED",
	deratedDetail = "%d MW · %s",
	filterAlarm = "Filter alarm",
	heatAlarm = "Heat alarm",
	off = "OFF",
	offDetail = "By plan · 0 MW",
	starting = "STARTING",
	startingDetail = "GT spool-up · online at H.E. %02d",
	standby = "STANDBY",
	standbyDetail = "Awaiting dispatch · 0 MW",
	running = "RUNNING",
	runningDetail = "As bid · %d MW",
}

Strings.Button = {
	plan = "Plan",
	advanced = "Advanced",
	runPlan = "Run this plan",
	useSuggested = "Use suggested plan",
	nextDay = "Start next market day",
	showNotes = "Show the notes",
	replayWalk = "Replay walkthrough",
	walkthroughOffer = "New: guided walkthrough. Take it now?",
	walkthroughYes = "Take it",
	walkthroughNo = "Not now",
	thanks = "Thanks",
	getBadge = "Get the supporter badge",
	on = "  On",
	off = "  Off",
	reducedMotion = "Reduced motion",
	colorblind = "Colorblind shapes",
	advancedView = "Advanced view",
	standardView = "Standard view",
	walkYard = "Walk the yard",
	bidding = "Bidding",
	alarms = "Alarms",
	summary = "Market day summary",
	leaderboard = "Leaderboard",
	howToPlay = "How to play",
	supporter = "Supporter",
	settings = "Settings",
	home = "Home",
	hide = "Hide",
	hmi = "HMI",
}

Strings.Ticker = {
	hourBlank = "Hour ending —",
	hour = "Hour ending %02d",
	loadBlank = "Load —%",
	load = "Load %d%%",
	priceBlank = "Real-time price $—/MWh",
	price = "Real-time price $%.2f/MWh",
	outputBlank = "Output — MW",
	output = "Output %.0f MW",
}

Strings.Grade = {
	A = "Grade A  Within 10% of a perfect bid.",
	B = "Grade B  At least 75% of a perfect bid.",
	C = "Grade C  At least 55% of a perfect bid.",
	D = "Grade D  At least 35% of a perfect bid.",
	F = "Grade F  Below 35% of a perfect bid.",
	none = "Grade  The day has not been scored.",
}

Strings.Report = {
	bestNone = "Best call  No hour paid more than it burned.",
	best = "Best call  Hour ending %02d made %s at %d MW.",
	tryKeep = "One thing to try tomorrow  Keep this shape. The hours you ran were the ones that paid.",
	tryOff = "One thing to try tomorrow  Take hour ending %02d Off. It lost %s.",
	tryThin = "One thing to try tomorrow  Hour ending %02d cleared at %s/MWh with %d MW.",
	gasLoss = "Gas spike. Fuel was about $91/MWh, so hours left online lost money.",
	windLoss = "Windy night. Hours below $0/MWh paid the grid to take the power.",
	shoulderLoss = "Shoulder. Prices sat near $46/MWh, so a block left online lost money.",
	heatWin = "Heat wave. The afternoon add, about $30/MWh plus 35%, made this day.",
	emergencyWin = "Grid emergency. Hour ending 15, capped at $250/MWh, carried the day.",
	price = "Real-time price",
	output = "Output",
	profit = "Profit",
}

Strings.Aim = {
	done = "Done",
	invite = "When you want",
	later = "Later",
	card = "Goals  Optional. No penalty for skipping.",
	personalBest = "Personal best",
	personalBestDetail = "Beat your best day. The record only goes up.",
	clean = "Clean day",
	cleanDetail = "Finish a day with no trip.",
	afternoon = "Afternoon peak at Max",
	afternoonDetail = "Hold Max through hours 13 to 18.",
	overnight = "Offline overnight",
	overnightDetail = "Take hours 1 to 6 Off and still finish with a profit.",
	accurate = "Close to the offer",
	accurateDetail = "Deliver at least 95% of the megawatts you offered.",
	five = "Five shifts",
	fiveDetail = "Finish five market days, on whatever days you play.",
}

Strings.Supporter = {
	title = "Supporter",
	owned = "Thank you. The badge and nameplate are cosmetic. They do not change MW, price, or profit.",
	offer = "A supporter pass is a thank-you. It adds a badge and a nameplate only.",
	notForSale = "Not offered in this place. A test pass prompts only in the TEST place. It never sells a restart or extra MW.",
	testOnly = "This prompts the TEST place pass only. It is a badge and a nameplate. It never sells a restart or extra MW.",
}

Strings.Day = {
	ordinaryWord = "Ordinary",
	ordinarySub = "Full-load fuel is about $57/MWh. Bid the shape you know.",
	heatWord = "Heat wave",
	heatSub = "Afternoon prices gain about $30/MWh, plus 35% of the price.",
	shoulderWord = "Shoulder",
	shoulderSub = "Prices sit near $46/MWh. Off can be the right bid.",
	gasWord = "Gas spike",
	gasSub = "Fuel is 1.6×, about $91/MWh at full load.",
	windWord = "Windy night",
	windSub = "Hours 1 to 6 can clear below $0/MWh.",
	emergencyWord = "Grid emergency",
	emergencySub = "Hour ending 15 is capped at $250/MWh.",
}

Strings.Hint = {
	dayType = "This day is not an ordinary spread. Read the morning line before you bid.",
	negative = "This price is below $0/MWh. Making power now pays the grid to take it.",
	derate = "The unit is derated. You make fewer MW until you answer the alarm.",
	trip = "The unit tripped. Output is 0 MW. A restart is free. Bypassing it is the risky call.",
	dismiss = "Dismiss",
}

Strings.Notice = {
	suggested = "We used the suggested plan. Open Bidding to set your own.",
	auto = "Auto plan used. You could have earned about %s more by bidding yourself.",
}

Strings.Warn = {
	word = "Projected loss",
	sub = "This plan is about %s for the day.",
}

Strings.Settings = {
	title = "Settings",
	hint = "Reduced motion keeps the flow dots at one speed and shows profit immediately. Colorblind adds a shape next to the status word.",
}

Strings.Rank = {
	heading = "Ranks",
	lockedWord = "Locked",
	analyst = "AI Analyst. Unlocks at Shift Supervisor.",
}

Strings.Summary = {
	notYet = "The summary posts when the market day ends.",
	profit = "Profit  ",
	best = "Personal best  ",
	perfect = "Perfect bid would have made  ",
	xp = "XP this day  %d    Rank  %s",
	rankUp = "Rank up. ",
	quiet = "Quiet shift. No alarms.",
	achievements = "Achievements",
	earned = "Earned",
	open = "Not yet",
	goalsOpen = "Open",
}

return Strings
