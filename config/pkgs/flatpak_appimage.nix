{ lib, self, ... }:
{
    services.flatpak = {
        enable = true;
        overrides.global.Environment.TZ = ":/run/host/monitor/localtime";
        packages = [
            { appId = "net.waterfox.waterfox"; origin = "flathub"; }
            { appId = "com.stremio.Stremio"; origin = "flathub"; }
            { appId = "md.obsidian.Obsidian"; origin = "flathub"; }
            { appId = "com.spotify.Client"; origin = "flathub"; }
            { 
                flatpakref = "https://flatpak.chronicler.pro/chronicler.flatpakref";
                sha256 = "1h4rabnmvvnp1v6hisb7i5jwiwq1wbymlaf8425ksh1lzrhzgq67";
            }
        ];
    };

    xdg.portal.enable = true;

    programs.appimage = {
        enable = true;
        binfmt = true;
    };
}
