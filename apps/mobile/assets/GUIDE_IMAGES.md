# Where the photos in assets/guide/ came from

The 8 example photos in `assets/guide/` (exterior, interior, product, at-work, food-drink, common-areas, rooms, team)
are **AI-generated images made for RevYne on 28 Nov 2026**. They are NOT from Google, not from Dhanda or any other
competitor, and not stock or scraped photos. No existing image was used as an input.

- **Tool:** OpenAI's image generation, run through the Codex CLI bundled in the owner's ChatGPT desktop app, on the
  owner's account, by the Android Claude session at the owner's request.
- **Prompts:** saved verbatim in `/Volumes/Samsung SSD/BRANDS/Revyen-tools/imagegen/run_guide3.sh` (outside the repo,
  on the SSD). The originals (full-size PNG) are in `/Volumes/Samsung SSD/BRANDS/Revyen-tools/imagegen/guide/`; the app
  copies are 900 px wide JPEGs made with ffmpeg.
- **What is in them:** a made-up premium clothing boutique, cafe and hotel in an Indian city. People in `team.jpg` are
  synthetic and not recognisable. The only text is the name "Vistrow Clothing" (the owner's own company name, drawn by
  the generator at the owner's request) on the sign, a wall and a shopping bag. No other brand, logo or sign.
- **Licence:** the generator's terms (OpenAI's terms of use) apply to its output on the owner's account. This note is
  not legal advice; the owner should confirm that the terms allow use in a commercial app before the public release.
- **In the app** each image is labelled "Example" on its card and the guide says Google wants photos you took
  yourself, so these are illustrations of what to shoot, not photos a business should upload.
- **Replace later:** swap in the owner's own photos or commissioned photography at any time by overwriting the files
  (same names), no code change needed.
