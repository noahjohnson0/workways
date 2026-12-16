# Dark by default

Anything an agent renders for a person to look at starts dark: HTML previews, reports, dashboards, charts, SVG and
PNG figures, screenshots of generated pages. A white background is never the default. Light is something the
viewer asks for (`prefers-color-scheme: light`, a toggle), not something the page assumes.

## HTML pages and previews

Set the dark colors on the base rules and put light ones behind the media query, so a viewer with no preference
gets dark:

```css
:root { color-scheme: dark; }
body { background: #0d1117; color: #e6edf3; }
a { color: #4493f8; }
code, pre { background: #151b23; }
th, td, h1, h2 { border-color: #3d444d; }
@media (prefers-color-scheme: light) {
  :root { color-scheme: light; }
  body { background: #ffffff; color: #1f2328; }
  a { color: #0969da; }
  code, pre { background: #f6f8fa; }
  th, td, h1, h2 { border-color: #d0d7de; }
}
```

## Charts as SVG (READMEs included)

GitHub and browsers pass the viewer's color scheme into an SVG loaded with `<img>`, so one file serves both.
Draw with classes, not inline `fill`, and give the classes dark values first:

```svg
<style>
.surf{fill:#191919}.ink{fill:#efefef}.ink2{fill:#9c9c9c}.grid{stroke:#2e2e2e}.s0{fill:#338ced}.s1{fill:#e76624}
@media (prefers-color-scheme: light){.surf{fill:#ffffff}.ink{fill:#191919}.ink2{fill:#666666}
.grid{stroke:#e6e6e6}.s0{fill:#257de0}.s1{fill:#f47230}}
</style>
<rect width="100%" height="100%" rx="6" class="surf"/>
```

Series colors take the dark-surface step of each hue, not the light one: the light steps lose contrast on a dark
surface. Check both modes with a palette validator if the chart has more than two series.

## Raster output (PNG, PDF, screenshots)

One mode only, so render dark. If a light copy is needed too, render it as a second file; don't flip the default.

## Why

A chart and a README preview were made light-on-white by default and the person reading them works in dark mode
everywhere. Fixing it after the fact meant redoing the chart's colors as classes. Starting dark costs nothing.
