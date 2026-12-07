--!strict
-- Shared snapshot shape sent from the server once or twice a second.
-- Remotes can only carry plain data, so this stays numbers, strings, and arrays.

export type AlarmResponseView = {
	id: string,
	label: string,
	cost: number,
}

export type AlarmView = {
	id: string,
	text: string,
	responses: { AlarmResponseView },
	urgent: boolean,
}

export type Snapshot = {
	phase: string,
	hourIndex: number,
	marketHours: number,
	phaseSecondsLeft: number,
	roundSecondsLeft: number,
	timeScale: number,
	forecast: { number },
	actual: { number },
	schedule: { number },
	outputMW: number,
	gtMW: number,
	stMW: number,
	price: number,
	priceIsActual: boolean,
	priceSpiked: boolean,
	lastRevenue: number,
	lastFuel: number,
	lastProfit: number,
	revenueTotal: number,
	fuelTotal: number,
	profit: number,
	heatRate: number,
	ambientF: number,
	startupHoursRemaining: number,
	tripped: boolean,
	alarms: { AlarmView },
	mascot: string,
	mascotText: string,
	notice: string,
	statusLine: string,
	bestProfit: number,
	tutorial: boolean,
	supporter: boolean,
	debug: boolean,
	leaderboardNote: string,
	fullDay: boolean,
	hasClearedHour: boolean,
	roundsCompleted: number,
	simpleHud: boolean,
	advancedUnlocked: boolean,
}

return {}
