class_name Lore extends RefCounted
## What the people before you left behind. Where: see place() in modules/story.gd.
## look: a picture in art/ (cave_<look>), title, text; where: how to find the spot

const FOUND := [
	{"title": "Log of the Alder", "look": "wreck", "where": ["beach", 1500.0, 7000.0], "text":
"14 September 1911. Survey vessel Alder, nine aboard.

Struck at two in the morning. No reef is marked here. No island is marked here.

By daylight we counted seven on the sand. The carpenter says she will not float again and I believe him. He is already taking her apart for the timber.

There are tracks above the tide line. Three toes, longer than my boot. Miss Marrow has measured one and will not say what she thinks."},
	{"title": "Marrow, first page", "look": "camp", "where": ["land", 900.0, 2600.0], "text":
"E. Marrow, botanist.

I have asked the men to call them birds. It is not wrong, and it keeps them calm.

The tree ferns behind this camp have been browsed evenly, as a hedge is cut. Something large comes through here on a round, and has done so for a very long time. We have pitched our tents on its road.

We move tomorrow."},
	{"title": "Marrow, the round", "look": "camp", "where": ["land", 6000.0, 12000.0], "text":
"Reyle keeps a tally on his axe handle, one notch for every herd. I keep mine in here. We agree on the main thing.

They leave the north before the snow, all of them, in one week. They do not go south. I have watched the southern plain for eleven days and nothing has arrived.

So where do they go?"},
	{"title": "T. Reyle, carpenter", "look": "grave", "where": ["land", 9000.0, 16000.0], "text":
"TOMAS REYLE
1874 - 1912

He heard the big one before we did, and he walked toward it so that we could walk away.

Built three boats. None of them was the trouble."},
	{"title": "Painted rock, by the light", "look": "painting0", "where": ["cave", 1, 0], "text":
"Beasts in red, people in black. The people are small and stand in a row. Nobody holds a spear.

Above them hangs a circle with nothing in it.

The soot from their lamps is still on the roof."},
	{"title": "Cook's mate", "look": "sitter", "where": ["cave", 1, 2], "text":
"If you find this I am Peter Hale of the Alder. I came in out of the snow with one torch.

It is warmer the lower you go. I thought that was my fever but I held the wall and it is true.

I heard them pass in the dark, on the other side of the rock. Not hunting. Walking. It took most of a night.

My light is finished. I am not very frightened."},
	{"title": "The Kittiwake", "look": "camp", "where": ["land", 14000.0, 24000.0], "text":
"Ilse Brandt, yacht Kittiwake, alone. 3 March 1978.

No radio. My chart has open water here. So has every chart, I suppose, or somebody would have come.

I found an axe with notches in the handle, forty-one of them, and then a camp, and then a stone with a name. I have been talking to him in the evenings. He is a good listener."},
	{"title": "Brandt, winter", "look": "camp", "where": ["land", 22000.0, 34000.0], "text":
"The old one came to the edge of my fire tonight. The scar over his eye has gone white. In the carpenter's drawing it is fresh.

That drawing is sixty-six years old.

He looked at the fire, then at me, then went back the way he came. He limps on the left side. So do I, now."},
	{"title": "Painted rock, the way down", "look": "painting1", "where": ["cave", 1, 5], "text":
"The same row of people, but here the red beasts walk among them, all in one direction. Down.

The smallest figures ride.

The empty circle is under their feet this time."},
	{"title": "Brandt, last page", "look": "sitter", "where": ["cave", 2, 1], "text":
"I followed them in. You can, if you stay behind the calves and carry no light.

Four shafts go on from this level, and the air that comes up is warm and smells of cut fern. I have rope for one.

I had meant to write down how to leave this country. I had it all worked out: the boat, the season, the current. It is in my other book, at the camp. Somebody should use it.

I want to see where they go."},
	{"title": "Painted rock, the count", "look": "painting0", "where": ["cave", 2, 4], "text":
"Marks in groups of ten, thousands of them, from the floor to as high as an arm can reach. Lower down they are worn smooth by people leaning there.

Each group begins with a small white circle and ends with a filled one.

They were counting winters."},
	{"title": "Marrow, the Deep", "look": "camp", "where": ["cave", 3, 1], "text":
"There is moss here. I sat down in it and laughed until I was ill.

It is a whole country with a roof on. The caps give the light, the rock gives the warmth, and every winter the land above comes downstairs and waits.

The painters lived here with them. I have found their hearths. They are not laid out to keep the animals off. They are laid out to leave room."},
	{"title": "The empty circle", "look": "painting1", "where": ["cave", 3, 5], "text":
"The last wall. The circle is painted in, finely, by many hands: a coast, two lakes, a river, snow at the top.

It is the country overhead, seen from above. No one who stood here can ever have seen it.

Red beasts climb out of it at one side and people at the other, and the oldest paint of all, almost gone, shows it closed. Ice to every edge. Everything that would live again is drawn below the line."},
	{"title": "Marrow, to whoever comes", "look": "sitter", "where": ["cave", 3, 9], "text":
"I could have gone home. Reyle's third boat was sound.

But think what is on the charts. Everything we ever wrote down, we came back for. I wrote to the Survey that the Alder struck an unmarked shoal in open sea, position doubtful, nothing to report. I put the letter in a bottle and it was the only lie I ever published.

They remember us, you know. The old one stood by me a while today, without the fire.

If you leave, leave quietly.

E. M., 1949"},
]

const GOALS := {
	"year": {"title": "Survive a year", "end": "A year", "text": "The same trees, the same light on them. You know which tracks belong to whom. Some mornings nothing in this country is afraid of you, and you are not sure when that began."},
	"map": {"title": "See the whole country", "end": "The whole country", "text": "There is no corner of it left that you have not stood in. It fits in the head now, all of it, the way a house does. It is on no other map."},
	"king": {"title": "End the Old King", "end": "The Old King", "text": "He was older than every name you found here. The valley is quiet tonight, and then, much later, it is not: something young tries its voice."},
	"deep": {"title": "Reach the Deep", "end": "The Deep", "text": "Warm air, and ferns. So this is where the country above goes in winter. You are not the first to stand here. You may be the first to do it with the way back still open."},
	"ship": {"title": "Build a ship and leave", "end": "Open water", "text": "The land is a dark line, then a doubt, then weather. When they ask, you say you were at sea the whole time. You leave quietly."},
}
const LOST := "The tide goes out. It comes in again, and somebody is lying on the sand."
