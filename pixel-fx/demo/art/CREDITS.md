# Demo art credits

`sprite.png` is an original 64x64 wizard in 16 colours, made for this demo in December 2026,
with AI help:

1. An image model on our own computer drew a picture that served as the sketch for the pose
   and the proportions: [Z-Image Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo)
   (Apache-2.0) with the
   [pixel art style LoRA by tarn59](https://huggingface.co/tarn59/pixel_art_style_lora_z_image_turbo)
   (Apache-2.0). The prompt named no artist, game or brand.
2. A script written by Claude (Anthropic) then drew the sprite pixel by pixel on a 64x64 grid,
   with a fixed palette of 16 colours and one light direction.

`sprite_palette.png` lists the sprite's 16 colours in row 0 and three replacement rows picked
by hand: ember, moss and frost. `tools/make_palette.gd` writes hue-turned rows instead, so
running it on this sprite replaces the picked ones.

Both files are by Revenantworks, under the same licence as the rest of the project
(Apache-2.0, see `LICENSE`). They are not part of `addons/pixel_fx/`.
