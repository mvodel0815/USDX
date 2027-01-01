# Neue Versionen des Originals übernehmen

Dieses Paket ist ohne das Original lauffähig und weiterentwickelbar. Wer neue Versionen übernehmen will, arbeitet mit dem Fork `github.com/mvodel0815/USDX`, Zweig `rampenlicht`:

1. `git remote add upstream https://github.com/UltraStar-Deluxe/USDX.git`, dann `git fetch upstream --tags`
2. `git merge vNEUE_VERSION` und Konflikte lösen. Am häufigsten betroffen: `UVideo.pas`, `UIni.pas`, `UScreenName.pas`
3. DLL-Versionen in `tools/win64-cross/config-win.py` mit der neuen offiziellen Portable abgleichen
4. Bauen und prüfen, siehe bauen.md

Ab der nächsten Version dekodiert das Original Videos in einem eigenen Thread und auf der Grafikkarte. Der Zweig `modern-ui` enthält die Oberfläche bereits für diesen Stand.
