# Zen Browser (`zen-browser`)

`modules/den/aspects/utilities/browsers/zen-browser/` exposes the `zen-browser`
den namespace (`inputs.den.namespace "zen-browser" false`), managing the
browser variant, profile settings, policies, extensions, search engines,
containers, and spaces through quirks.

| Aspect | Purpose |
|---|---|
| `zen-browser.full` | Aggregator for `zen-browser._` plus `zen-browser.search._`. |
| `zen-browser.entry` | Imports the matching `zen-browser-flake` home module, sets default browser / Niri startup / Stylix target, and persists the profile. |
| `zen-browser.profileSettingsCollector` | Folds `zenProfileSettings` quirk fragments into `programs.zen-browser.profiles.<profileName>`. |
| `zen-browser.searchEnginesCollector` | Folds `zenSearchEngines` quirk fragments into `search.engines` with Papirus icons. |
| `zen-browser.search.{search,nix,wikis,dictionaries}` | Prebuilt search engine collections (`@np`, `@nx`, `@ng`, etc.). |
| `zen-browser.extensions` | Installs extensions from `firefox-addons` (uBlock Origin, Dark Reader, Proton Pass, Vimium C, Addy.io) and pre-configures uBlock/Dark Reader. |
| `zen-browser.policies` | Enterprise privacy/telemetry policies (`NoDefaultBookmarks = true`, tracking protection, EME). |
| `zen-browser.settings` | `about:config` defaults and workspace container enforcement. |
| `zen-browser.bookmarks` | Bookmarks placeholder (`settings = []`). |
| `zen-browser.containers.example` / `zen-browser.spaces.examples` | Reference aspects showing `containers` and `spaces` via `zenProfileSettings`. |

<!-- toc -->

- [Enabling and profile settings](#enabling-and-profile-settings)
- [Selecting the Zen variant via `user.preferences.browser`](#selecting-the-zen-variant-via-userpreferencesbrowser)
- [Customizing via quirks (`zenProfileSettings` and `zenSearchEngines`)](#customizing-via-quirks-zenprofilesettings-and-zensearchengines)
  * [Containers, spaces, and `about:config`](#containers-spaces-and-aboutconfig)
  * [Custom search engines](#custom-search-engines)
- [Persistence](#persistence)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and profile settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  zen-browser.full
];

# modules/users/<user>/entry/<user>.nix
settings.zen-browser.profileSettingsCollector.profileName = "warrior"; # defaults to user.userName
```

Note that `zen-browser.full` also includes `zen-browser.containers.example` and
`zen-browser.spaces.examples` via `zen-browser._`; if you define your own
containers/spaces (like `modules/users/yasu/aspect/zen-settings.nix`), include
only the specific `zen-browser.*` aspects you want instead of `zen-browser.full`
to avoid merging the example containers/spaces.

## Selecting the Zen variant via `user.preferences.browser`

`zen-browser.entry` inspects `user.preferences.browser`:

- When `preferences.browser` starts with `"zen"` (for example `"zen-beta"`,
  `"zen-twilight"`, `"zen-twilight-official"`), the `"zen-"` prefix is stripped
  to select `inputs.zen-browser.homeModules.<variant>`, and `zen-browser.entry`:
  - sets `setAsDefaultBrowser = true` and `BROWSER = preferredBrowser`;
  - adds a Niri `spawn-at-startup` entry;
  - clears `xdg.mimeApps` associations for `text/plain` and `application/json`.
- Otherwise it falls back to `inputs.zen-browser.homeModules.beta` without
  overriding the default browser.

## Customizing via quirks (`zenProfileSettings` and `zenSearchEngines`)

### Containers, spaces, and `about:config`

Contribute to `zenProfileSettings` from any user aspect (see
`modules/users/yasu/aspect/zen-settings.nix`):

```nix
den.aspects.<user>.zen-settings = {
  zenProfileSettings = {
    settings."font.cjk_pref_fallback_order" = "ja,zh-cn,zh-hk,zh-tw,ko";

    containersForce = true;
    containers."Personal" = {
      id = 1;
      color = "purple";
      icon = "fingerprint";
    };

    spacesForce = true;
    spaces."Personal" = {
      icon = "☕";
      position = 1;
      container = 1;
    };
  };
};
```

`profileSettingsCollector` folds all `zenProfileSettings` fragments with
`lib.recursiveUpdate` and keeps `bookmarks.force` in sync with
`policies.NoDefaultBookmarks`.

### Custom search engines

Contribute to `zenSearchEngines` (either a plain attrset or a function taking
`{pkgs, iconBasePath, ...}` where `iconBasePath` points to 48x48 Papirus
icons; see `modules/users/yasu/aspect/zen-search-engines.nix`):

```nix
den.aspects.<user>.personal-zen-search-engines = {
  zenSearchEngines = {iconBasePath, ...}: {
    weblio-jp = {
      name = "Weblio辞書";
      template = "https://www.weblio.jp/content/{searchTerms}";
      icon = "${iconBasePath}/apps/com.github.ryonakano.louper.svg"; # optional
      aliases = ["@wj"];
    };
  };
};
```

## Persistence

`zen-browser.entry` persists `.config/zen/${user.userName}` via `persistUser`.

## Caveats

- **Keep `profileName` aligned with Stylix and persistence.** `zen-browser.entry`
  hardcodes `stylixHMSettings.targets."zen-browser".profileNames = ["${user.userName}"]`
  and `.config/zen/${user.userName}`; leave `profileName` at its default
  (`user.userName`) unless you also override those paths.
- **Avoid `zen-browser.full` if you declare custom `spaces`/`containers`.**
  `zen-browser._` pulls in `containers.example` and `spaces.examples`, which
  can collide with your own IDs/positions.
