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

	ppm, err := parse_ppm(os2.args[1])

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

PPM_Format :: enum {
	P3, // text
	P6, // binary
}
PPM :: struct {
	pixels: []rl.Color,
	format: PPM_Format,
	width:  int,
	height: int,
}
PPM_Error :: enum {
	Invalid_Format,
}
Parse_Error :: union {
	os2.Error,
	PPM_Error,
}
parse_ppm :: proc(path: string) -> (result: PPM, err: Parse_Error) {
	data := os2.read_entire_file(path, context.allocator) or_return

	r := new_reader(data)

	// first line
	first_line := reader_read_line(&r)
	switch first_line {
	case "P6":
		result.format = .P6
	case "P3":
		result.format = .P3
	case:
		err = PPM_Error.Invalid_Format
		return
	}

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
	maxValue, ok3 := strconv.parse_uint(third_line)
	assert(ok3)

	pixels := make([]rl.Color, width * height)
	pixel_idx := 0
	switch result.format {
	case .P6:
		{
			rest := reader_read_rest(&r)
			switch maxValue {
			case 255:
				for i := 0; i < len(rest); i += 3 {
					r := rest[i]
					g := rest[i + 1]
					b := rest[i + 2]
					pixels[pixel_idx] = rl.Color{r, g, b, 0xff}
					pixel_idx += 1
				}
			case 65535:
				for i := 0; i < len(rest); i += 6 {
					r16 := read_u16_be(rest[i:i + 2])
					g16 := read_u16_be(rest[i + 2:i + 4])
					b16 := read_u16_be(rest[i + 4:i + 6])

					r := u8(f32(r16) / f32(maxValue) * 255.0)
					g := u8(f32(g16) / f32(maxValue) * 255.0)
					b := u8(f32(b16) / f32(maxValue) * 255.0)

					pixels[pixel_idx] = rl.Color{r, g, b, 0xff}
					pixel_idx += 1
				}
			case:
				panic("invalid maxValue found")
			}
		}
	case .P3:
		{
			for {
				line := reader_read_line(&r)
				if line == "" {
					break
				}
				parts := strings.fields(line)
				for i := 0; i < len(parts); i += 3 {
					r, ok1 := strconv.parse_uint(parts[i])
					g, ok2 := strconv.parse_uint(parts[i + 1])
					b, ok3 := strconv.parse_uint(parts[i + 2])
					assert(ok1 && r <= maxValue && ok2 && g <= maxValue && ok3 && b <= maxValue)
					if maxValue != 255 {
						r = uint(f32(r) / f32(maxValue) * 255.0)
						g = uint(f32(g) / f32(maxValue) * 255.0)
						b = uint(f32(b) / f32(maxValue) * 255.0)
					}
					pixels[pixel_idx] = rl.Color{u8(r), u8(g), u8(b), 0xff}
					pixel_idx += 1
				}
			}
		}
	}

	assert(pixel_idx == result.width * result.height)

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

read_u16_be :: proc(buf: []byte) -> u16 {
	assert(len(buf) == 2)
	h := u16(buf[0])
	l := u16(buf[1])
	return h << 8 | l
}
