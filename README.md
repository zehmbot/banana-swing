# Banana Swing

A 3D Windows game made with Godot. Hold the mouse button or space bar to swing, let go to fly, and collect bananas.
P or Escape pauses, and M turns the sound on and off. The best banana count is saved on your computer.

## The Windows game

The game is one file, build/windows/BananaSwing.exe, made by running start.sh.
While the test version is running it can also be downloaded at /BananaSwing.exe.
Windows may show a warning because the file is not signed; choose "More info" and then "Run anyway" if you trust where you got it.

## The test version

Run `PORT=3000 sh start.sh` and open port 3000 in a browser.
Open it with ?seed=12 on the address to repeat one run.
Run `sh test.sh` for the automated tests, which also check 200 runs of 50 trees and take a minute or two.

## What has been tested

The automated tests pass, and several runs were played in the browser version by a test script, up to ten trees, along with the start, pause and end screens.
The Windows .exe is built but has not been run, so its speed, shadows, sound and saved best count still need a try on a Windows computer.

## Font

Fredoka, under the SIL Open Font License, in the fonts folder.
