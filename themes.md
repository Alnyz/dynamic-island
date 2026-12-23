# Theme settings

A theme is a folder with a `theme.json` and, if you want, a picture. This page lists what you can put in `theme.json`, and how to [share your theme](#share-your-theme) or [use someone else's](#use-someone-elses-theme).

## Start here

The quickest way is to set up the look in Settings → Look and Settings → Themes, then press "Save as theme…". The island writes the `theme.json` for you.

To write one by hand, make a folder in `~/.local/share/dynamic-island/themes/`. Its name may only have lowercase letters, digits and dashes:

```
~/.local/share/dynamic-island/themes/
└── my-theme/
    ├── theme.json
    └── background.png    (optional)
```

Only `name` is required, so this is a working theme:

```json
{
  "name": "My theme",
  "style": { "accent": "#ff9e64" }
}
```

Applying a theme sets everything on this page. Whatever you leave out goes back to its default, not to what the person had before.

## The top level

| Key | What it is |
|---|---|
| `name` | The name shown in Settings, up to 40 characters. Required. |
| `author` | Your name, up to 40 characters. |
| `style` | Colours, see-through, picture and icons. See below. |
| `shape` | Sizes. See below. |

`<` is removed from the name and author.

## `style`

### Colours

Write colours as `"#rrggbb"`. Short ones like `"#fff"`, names like `"red"` and colours with transparency don't work.

| Key | What it changes | Default |
|---|---|---|
| `mode` | `"dark"`, `"light"` or `"system"` (Plasma's colour scheme) | `"dark"` |
| `color` | The island itself, instead of the dark or light one | `""` |
| `accent` | Highlights, such as switched-on buttons | `"#0a84ff"` |
| `textColor` | Main text and icons | `""` |
| `dimTextColor` | Fainter text, such as hints and small labels | `""` |
| `cardColor` | The cards in the open panel | `""` |
| `buttonColor` | Buttons | `""` |
| `coverTint` | `true` gives the music controls the album cover's colour | `false` |

`""` lets the island pick the colour. With `color` set, it picks text, cards and buttons to go with it, so `accent` and `color` can be enough for a whole theme.

### See-through and glass

| Key | What it changes | Default |
|---|---|---|
| `opacity` | How solid the island is, from 20 to 100 | 100, or 78 with `translucent` |
| `translucent` | `true` blurs what shows through. You only see it with `opacity` below 100. | `false` |
| `glass` | `true` makes the island solid at the top and clear at the bottom | `false` |
| `glassTint` | How dark the glass is, from 0 (clear) to 100 | 50 |

With `glass` on, `opacity` and `translucent` do nothing, and `cardColor` and `buttonColor` become a thin see-through layer. `glassTint` only counts with `glass` on.

The blur needs KWin's blur effect. A theme can't set how strong it is, because that affects every window.

### Picture

| Key | What it changes | Default |
|---|---|---|
| `background` | A picture behind everything, by file name: `"background.png"` | `""` (none) |

- It must be a PNG, JPEG or WebP, up to 2 MB and 2560 pixels a side.
- It must be in the theme's own folder. Paths, links to other files and web addresses don't work.
- It covers `color`, and gets as see-through as `opacity` or `glass` makes the island. Set `color` to something close to the picture anyway: the text, cards and buttons you leave out are picked to go with it.

### Icons, font and style

| Key | What it changes | Default |
|---|---|---|
| `look` | `"notch"` joins the top edge, `"pill"` floats below it | `"notch"` |
| `systemIcons` | `true` uses your icon theme instead of the island's icons | `false` |
| `systemFont` | `true` uses the system's font instead of Inter | `false` |

## `shape`

Whole numbers, in pixels.

| Key | What it changes | From | To | Default |
|---|---|---|---|---|
| `height` | Height when closed | 24 | 48 | 32 |
| `idleWidth` | Width when nothing is happening | 100 | 320 | 180 |
| `compactWidth` | Width when closed and showing something, like a song | 160 | 420 | 260 |
| `radius` | How round the corners are | 0 | 20 | 12 |
| `ears` | The curves where the notch meets the top edge | 0 | 16 | 8 |

## Everything at once

```json
{
  "name": "Everything",
  "author": "Your name",
  "style": {
    "look": "pill",
    "mode": "dark",
    "color": "#1f1b3a",
    "accent": "#ff9e64",
    "textColor": "#fff1e0",
    "dimTextColor": "#d9c2d6",
    "cardColor": "#2f2850",
    "buttonColor": "#40366a",
    "coverTint": false,
    "opacity": 85,
    "translucent": true,
    "glass": false,
    "glassTint": 50,
    "background": "background.png",
    "systemIcons": false,
    "systemFont": false
  },
  "shape": {
    "height": 32,
    "idleWidth": 180,
    "compactWidth": 260,
    "radius": 16,
    "ears": 8
  }
}
```

This one needs a `background.png` next to it. Take that line out if you have no picture.

## Trying your changes

The island reads themes when it starts. After editing a `theme.json` by hand:

1. Click another theme in Settings → Themes.
2. Restart the island.
3. Click yours.

If you skip the first step, the look from before your edit is kept as an extra "My look" theme. You can delete it.

## Share your theme

Post it in [Themes on GitHub Discussions](https://github.com/Alnyz/dynamic-island/discussions/categories/themes):

1. In Settings → Themes, right-click your theme and choose "Open folder".
2. Go up one folder, right-click your theme's folder and compress it to a zip.
3. Start a new discussion in Themes. Add the zip and a screenshot of the island closed and open.

If your theme has a picture, it must be your own or free to share.

To have your theme come with the app, open a pull request. See [Making a theme](CONTRIBUTING.md#making-a-theme).

## Use someone else's theme

1. Download the zip from [Themes](https://github.com/Alnyz/dynamic-island/discussions/categories/themes) and unpack it.
2. In Settings → Themes, press "Import folder…" and choose the folder that has the `theme.json` in it.
3. Click the theme to apply it.

## When something is wrong

- The theme isn't in the list: `theme.json` isn't valid JSON, has no `name` or is over 64 KB, the picture is missing or breaks a rule above, or the folder's name has other characters in it. "Import folder…" tells you which of these it is, and fixes the folder's name.
- One setting does nothing: its name or value is wrong, so the default is used. Numbers and `true`/`false` go without quotes. A number that is too low or too high becomes the nearest allowed one.

## What a theme can't change

Blur strength, the lens effect on glass, whether the music bars follow the sound, and the clock format stay as each person set them. A theme can't run code.
