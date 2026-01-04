# Image Viewer

- convert to PPM
  - `magick test.svg -resize 600 -depth 8 -define ppm:format=raw output.ppm`
  - `magick test.svg -resize 600 -depth 8 -compress none output.ppm`
- p6(binary) parsing, big-endian
- p3(text) parsing
- hi-dpi handling

  ```c
  int GetScreenWidth(void);   // 当前逻辑屏幕宽度
  int GetScreenHeight(void);  // 当前逻辑屏幕高度

  int GetRenderWidth(void);   // 当前渲染宽度（考虑 HiDPI）
  int GetRenderHeight(void);  // 当前渲染高度（考虑 HiDPI）

  Vector2 GetWindowScaleDPI(void); // 窗口缩放因子，例如 (2, 2)
  ```

- handle maxValue that is not 255
  - `magick test.svg -resize 600 -depth 16 -compress none output.ppm` to produce a PPM whose maxValue is 65535
