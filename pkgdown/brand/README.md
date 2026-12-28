# medfit artwork

The Yazd series uses a windcatcher (بادگیر) for medfit. The three nodes
trace the direct and indirect paths. The bilingual artwork comes from
the Inside variant of the Yazd series, centered on a transparent square
to reserve the same space before and after the image loads. Lettering is
outlined so exports do not depend on installed fonts.

The small icon in `pkgdown/favicon/favicon.svg` uses a simplified tower
and paths without lettering. Keep manifest paths relative so both the
release site and its dev subdirectory can load the icons.

From the repository root, use librsvg and ImageMagick to export the assets.

```sh
rsvg-convert pkgdown/brand/medfit.svg > man/figures/logo.png
(
  cd pkgdown/favicon || exit 1
  rsvg-convert -w 96 favicon.svg > favicon-96x96.png
  rsvg-convert -w 180 favicon.svg > apple-touch-icon.png
  rsvg-convert -w 192 favicon.svg > web-app-manifest-192x192.png
  rsvg-convert -w 512 favicon.svg > web-app-manifest-512x512.png
  magick web-app-manifest-512x512.png -define icon:auto-resize=64,48,32,16 favicon.ico
)
```
