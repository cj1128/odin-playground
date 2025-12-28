package main

import "core:bytes"
import "core:fmt"
import "core:os/os2"
import "core:strconv"
import "core:strings"
import rl "vendor:raylib"

main :: proc() {
	if len(os2.args) < 2 {
		fmt.println("usage: ./imageviewer <ppm>")
		os2.exit(1)
	}

	ppm, err := parse_p6(os2.args[1])
	if err != nil {
		fmt.eprintf("failed to parse PPM file: %v\n", err)
		os2.exit(1)
	}

	pwidth := i32(ppm.width)
	pheight := i32(ppm.height)

	rl.InitWindow(pwidth, pheight, "Image Viewer")
	rl.SetTargetFPS(60)

	ratio := rl.GetWindowScaleDPI()
	width := i32(f32(pwidth) / ratio[0])
	height := i32(f32(pheight) / ratio[1])

	rl.SetWindowSize(width, height)

	img := rl.GenImageColor(pwidth, pheight, rl.WHITE)
	for y in 0 ..< pheight {
		for x in 0 ..< pwidth {
			color := ppm.pixels[y * pwidth + x]
			rl.ImageDrawPixel(&img, x, y, color)
		}
	}
	texture := rl.LoadTextureFromImage(img)

	for !rl.WindowShouldClose() {
		rl.BeginDrawing()

		rl.DrawTexturePro(
			texture,
			{0, 0, f32(pwidth), f32(pheight)},
			{0, 0, f32(width), f32(height)},
			{0, 0},
			0,
			rl.WHITE,
		)

		rl.EndDrawing()
	}

	rl.CloseWindow()
}

PPM :: struct {
	pixels:   []rl.Color,
	width:    int,
	height:   int,
	maxValue: int,
}

PPM_Error :: enum {
	Invalid_Width_Or_Height,
}
Parse_Error :: union {
	os2.Error,
	PPM_Error,
}
parse_p6 :: proc(path: string) -> (result: PPM, err: Parse_Error) {
	data := os2.read_entire_file(path, context.allocator) or_return

	r := new_reader(data)

	// magic line
	first_line := reader_read_line(&r)
	assert(first_line == "P6")

	// second line: width & height
	second_line := reader_read_line(&r)
	parts := strings.split(second_line, " ")
	assert(len(parts) == 2)
	width, ok1 := strconv.parse_int(parts[0])
	height, ok2 := strconv.parse_int(parts[1])
	assert(ok1 && ok2)
	result.width = width
	result.height = height

	// third line: max value
	third_line := reader_read_line(&r)
	assert(third_line == "255")
	result.maxValue = 255

	rest := reader_read_rest(&r)
	pixels := make([]rl.Color, width * height)

	pixel_idx := 0
	for i := 0; i < len(rest); i += 3 {
		r := rest[i]
		g := rest[i + 1]
		b := rest[i + 2]
		pixels[pixel_idx] = rl.Color{r, g, b, 0xff}
		pixel_idx += 1
	}
	result.pixels = pixels[:]

	return
}

Reader :: struct {
	data:  []u8,
	index: int,
}

Reader_Error :: union {}

new_reader :: proc(data: []u8) -> Reader {
	return Reader{data, 0}
}

reader_read_line :: proc(r: ^Reader) -> string {
	idx := bytes.index_byte(r.data[r.index:], '\n')
	buf: []byte

	if idx == -1 {
		buf = r.data[r.index:]
		r.index = len(buf)
	} else {
		buf = r.data[r.index:r.index + idx]
		r.index += idx + 1
	}

	return string(buf)
}

reader_read_rest :: proc(r: ^Reader) -> []byte {
	return r.data[r.index:]
}
