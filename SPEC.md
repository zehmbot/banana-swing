# Banana Swing

A 3D Windows game made with Godot, where a monkey climbs trees for bananas and swings deeper into the jungle for more, for anyone who wants a quick, easy game where the banana count is the score.

## What it does

- The jungle, trees, monkey and bananas are all in 3D, and the camera follows from just behind and to one side so you can see how far the next branch is.
- The monkey climbs the trunk on his own, and you press and hold one button (mouse or space bar) to grab a branch and swing, then let go to fly to the next tree without any steering.
- The branch he will catch lights up, and the grab is forgiving when he is close.
- He picks up bananas by touching them as he climbs or flies, and each one adds a point to the count on screen.
- Each new tree has its height, distance, side of the path and bananas placed differently, always within reach.
- Missing a swing ends the run, shows your banana count and lets you start again right away.

## Not in the first version

- There will be no free walking, steering or camera controls.
- There will be no enemies, hazards, power-ups or levels, only one endless run of trees.
- There will be no version for phones, web browsers, Mac or Linux.
- There will be no online leaderboard or accounts.

## How it plays

- The monkey climbs the trunk by himself, and you press and hold the mouse or space bar to grab the lit branch and swing, then let go to fly to the next tree.
- Letting go is the one skill to repeat, because a well-timed release carries you through an arc of bananas and onto the next trunk, where he grips on by himself.
- Each banana adds one point, and staying on a trunk lets you climb toward a bunch near the top, but once he passes the last branch you can reach, he slips down and the run ends.
- The grab is generous when he is close to the lit branch, and the first two gaps are short and slow so your first swing is easy to make.
- Gaps grow a little wider and branches sit at more varied heights as you pass more trees, but every gap can always be crossed.
- Missing a branch or a trunk ends the run, and one press starts a new one, with the goal of beating your best banana count.

## Screens

- The start screen shows the monkey on his first trunk in the 3D jungle, one line saying "Hold to swing, let go to fly", and your best count.
- The play screen shows the trees ahead, the lit branch, the bananas and a large banana count at the top.
- The end screen sits over the jungle and shows this run's bananas, your best count and "Press to try again".

## Look

- The mood is a warm jungle evening like a toy diorama, with a peach sky (#FFB877) fading to coral (#F2766B) and distant trees fading into a deep teal haze (#1F5C5A).
- Trunks are chunky rounded columns in plum brown (#5A3440), leaves are faceted clumps in leaf green (#3E8E5A), and the lit branch glows cream (#FFF3C4).
- The monkey is built from rounded shapes in cocoa brown (#8A4B2A) with a tan face (#F3C99A), big round ears and a long curly tail that whips as he swings.
- Bananas are bright yellow (#FFD93B), turn slowly so they are easy to spot, and pop with a small bounce and a floating +1.
- Text uses the rounded typeface Fredoka, in dark plum (#3A1F2B) on cream panels so it is easy to read.

## Stack

- game engine: Godot 4, a free game engine. It already has 3D drawing, camera, lights, sound and menus, so we need no other tools to run the game.
- programming language: GDScript, Godot's own language. It is the simplest way to write a small game in Godot.
- 3D graphics: Godot's Compatibility renderer, its lighter drawing mode. Our toy-like shapes don't need more, and it works on more older computers.
- swing and climbing: Our own small set of movement rules, run at a steady rate and smoothed on screen by Godot. We can make the grab forgiving, and the swing should feel the same on slow and fast computers.
- art and sound: Shapes built in Godot, our own short sound effects, and the Fredoka font with its licence. Everything comes inside the game, so it plays without an internet connection.
- saving: A small file on your computer that holds your best count. One number needs no database.
- the finished game: A single Windows .exe file with everything packed inside. You double-click it to play, with no browser or server.

## How it gets built

- Set up the Godot project with a simple 3D scene and a test mode that reports the screen, score, monkey, branches and bananas.
- Export an early .exe and check that it opens and runs smoothly on your Windows computer.
- Build the climb, grab, swing and flight with plain shapes and the follow camera, then try it with mouse and keyboard and adjust until distances are easy to judge and it feels fun.
- Add the endless run of varied trees with bananas and the score, and check by automatic test that every next tree can be reached.
- Add the start screen, pause, mute, saved best count and the end screen with an instant restart.
- Shape the monkey, trees and jungle, add the sounds, and test full runs using the final .exe.

## Research

- Similar browser games already exist, such as Monkey Bounce on GamePix (hold to grab a palm leaf, let go to fly on) and Tree Hop on Y8 (hop between bamboo trees), though I only saw search summaries and did not play them.
- People like swinging that uses one button and feels smooth, as in Stickman Hook, so use one button to hold on and let go.
- Reviews of several swinging games complain about imprecise controls and unclear grabs, so make it obvious which branch the monkey will catch and be generous when he is close.
- Missed swings and repetition can frustrate players, so make restarting instant and vary where the trees and bananas are.
- My searches did not show a game that clearly combines climbing a trunk for bananas with swinging to the next tree, so try that simple loop first, with a banana count as the score.

## Original idea

A monkey that climbs trees to get bananas, bananas are the poiints and he should swig to other trees to get the bananas
