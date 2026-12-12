# Storm mode assets

Nothing here is required to build: until the files exist, every storm view
draws a matching gradient sky and plays no sound.

## The four stage loops

Process each Higgsfield clip (seamless loop, one shared color grade, HEVC,
1080x1920, no audio track, 30 to 80 MB for all four), then put them in a new
folder `TakeItCaptive/Resources/Storm/` with exactly these names:

| Stage | File |
| --- | --- |
| 1 Gathering | `storm_stage1_gathering.mov` |
| 2 Building | `storm_stage2_building.mov` |
| 3 Raging | `storm_stage3_raging.mov` |
| 4 Breaking | `storm_stage4_breaking.mov` |

`.mp4` or `.m4v` with the same names also work. The folder is inside the
synced `TakeItCaptive` group, so the files join the app target on their own.

Example export on a Mac (trim and loop first in your editor):

```
ffmpeg -i gathering.mp4 -an -vf "scale=1080:1920:force_original_aspect_ratio=increase,crop=1080:1920" -c:v hevc_videotoolbox -tag:v hvc1 -b:v 6M storm_stage1_gathering.mov
```

## Stills (widget and Home)

One still per stage, about 1000 px on the long side, JPEG or PNG, dropped into
the image sets that already exist in BOTH asset catalogs:

- `TakeItCaptive/Resources/Assets.xcassets/sky_storm_stage1_gathering.imageset` (and stage2_building, stage3_raging, stage4_breaking)
- `TakeItCaptiveWidget/Assets.xcassets/` (same four names)

WidgetKit will not draw very large images, so keep the widget copies small.

## Sounds (placeholders)

Optional. Put licensed or recorded files in `TakeItCaptive/Resources/Storm/`
with these names (`.caf`, `.m4a`, `.mp3` or `.wav`):

- `storm_rain_loop` (looping rain during the round)
- `storm_thunder_steady`, `storm_thunder_strong`, `storm_thunder_full` (one per loudness band)
- `storm_sunrise` (the win)

A missing file is simply silent.
