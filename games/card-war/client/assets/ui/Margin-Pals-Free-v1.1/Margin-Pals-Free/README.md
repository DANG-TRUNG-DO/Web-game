# Margin Pals · Free

Doodle UI kit by TChepyxa · v1.1

Extract the complete folder and open `demo.html` in a browser. Choose Assets to browse the artwork, filter by group and inspect source files. Settings and game progress last until you reload the page. The free edition includes a pause menu, sound controls and a short star game. The full edition keeps all shared icon and UI paths unchanged.

## Artwork

- 40 individual icons in SVG and five transparent PNG sizes. Choose 32, 64, 128, 256 or 512 px under `icons`.
- 24 UI sprites, counting button and control states separately. You get 8 buttons, 2 panels, 6 controls, 2 meters, 5 decor, 1 paper background.
- The sizes, vector copies, font and atlas do not count toward the artwork totals.
- `catalog.json` maps each asset ID to its relative file paths. The previews show example arrangements. Labels are separate from the button skins so you can write your own.

## Building a menu

1. Place `ui/panels/notebook.png` behind your menu. Keep the left margin clear of text.
2. Start with `ui/buttons/sun-normal.png`. Swap the final word for hover, pressed or disabled as needed. Leave the image bounds fixed and move the content down 12 source pixels when pressed.
3. For the volume slider, center the knob over the track and move it horizontally. For a health meter, place fill-life at x 26, y 26 inside meter-empty. Clip the fill from the right as health drops.
4. Use the SVGs for color edits. The ink is #22294F, the paper is #FFF8E6, and the marker colors include #FFD051, #FF786D, #76DABA and #8CCAFF.

## Resizing and sprites

`nine-slice.json` provides 13 sets of border insets measured from each edge of the source PNG, in pixels. Preserve the corners and stretch the center. Scale the insets by the same factor if you resize a source image before import. Keep your target dimensions above the sums of opposite insets at the chosen display scale.

`atlas/icons-128.json` describes the matching PNG. Each 128 px icon has a 4 px transparent gutter. Rectangles start from the top left. Use the JSON from the same edition as the atlas.

## Hand-drawn type

`letters/margin-pals.fnt` and the adjacent white PNG form a text-format BMFont. Import them together and tint the sprites to match your UI. The alphabet includes uppercase English and Russian letters, digits and selected punctuation. See `letters/characters.txt` for the glyph list. Use uppercase labels. The included SVG contains the original letter outlines.

## Usage

See LICENSE.txt for the license terms. Keep these assets inside your project when distributing a game. The local demo includes downloadable source files and is intended for private preview.
