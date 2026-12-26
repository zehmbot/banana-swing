set -e
godot-game windows BananaSwing.exe
mkdir -p build/web
cp build/windows/BananaSwing.exe build/web/BananaSwing.exe
exec godot-game serve
