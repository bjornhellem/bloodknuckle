class_name Story
## The plot, one page per level. Written in the second person so it fits every fighter.
const CHAPTERS := {
	neon_gutter=["FINAL NOTICE", "The letter under your door says you owe three months' rent.\nYou have never paid a day late in your life.\n\nYou go down to argue, and your car is gone. Towed, against the debt.\nThe slip is stamped HARGROVE PROPERTIES and signed by the Foreman,\nwho collects for them out of the old subway station.\n\nThe office opens on Monday. You are not going to wait until Monday."],
	dead_weight=["TWO HUNDRED AND FOURTEEN NAMES", "The Foreman did not have your car. He had a list.\n\n214 names, all of them \"three months behind\". You know these people.\nThe widow from 4B pays in advance. The baker pays in cakes and cash.\nNext to forty names somebody has written SHIPPED,\nand an address by the docks: Gristle & Sons, Meat Wholesale.\n\nThey found the furniture there. Nobody has found the tenants."],
	blackout=["LIGHTS OUT", "The tenants were locked in a freezer truck, cold but alive.\nThey say Hargrove wants the whole neighbourhood empty by Friday.\n\nThe water taxi drops you back in town, and eleven streets go dark at once.\nIt is not a power cut. Someone pulled the plug.\nPeople leave a home that has no light and no heat.\n\nUnder the subway there is an old generator. Bring a flashlight."],
	house_edge=["WHERE THE RENT GOES", "The lights are on again, and the signal room gives up a courier's bag.\nIt is full of cash in small brown envelopes. Rent envelopes.\n\nEvery Friday they go to The Gilded Knuckle, Hargrove's casino,\nand come out again as winnings, with no names on them.\n\nIf your rent went in there, it is in the vault."],
	paper_trail=["PAPER TRAIL", "The vault had three envelopes with your handwriting on them.\nThree months, paid in full. Stamped RECEIVED, then hidden.\nNobody was ever behind. The debt was invented.\n\nThe envelopes prove it for you. The other 213 need the ledger,\nthe one the City Records Office swears does not exist.\nThe clerk who signs the evictions works nights,\nand so does the judge he shares his bonus with."],
	hard_hat=["WHAT IT WAS ALL FOR", "The ledger has a map folded into the back.\nFour city blocks with a red line around them: your home, the bakery, 4B.\nOver them, in gold ink, HARGROVE TOWER, PHASE TWO.\n\nThey needed the land, and tenants who pay cannot be thrown out.\nSo they made sure that nobody had paid.\n\nThe diggers are already there. So are the Foreman's two brothers,\nand they have heard what you did to him."],
	penthouse=["RENT IS DUE", "The top of the building site looks straight across at Hargrove Tower.\nHe lives up there, above everything he has taken.\n\nVictor Hargrove. The Landlord.\nYour car is in his private impound lot. He keeps one from every\nfamily he has put on the street, the way other men keep antlers.\n\nYou have the ledger, the envelopes and a very bad mood.\nGo up and collect."],
}
const ENDING := "The Landlord is evicted. By morning the ledger is on every front page,\nand 214 families have their keys back, with three months' rent returned.\nThe widow in 4B gets the penthouse. She says it is draughty.\n\nAnd %s has the car back.\nThere is a parking ticket on it.\n"

static func title(id: String) -> String:
	return CHAPTERS[id][0] if CHAPTERS.has(id) else ""

static func text(id: String) -> String:
	return CHAPTERS[id][1] if CHAPTERS.has(id) else ""
