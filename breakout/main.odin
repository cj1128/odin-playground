package main

import "core:fmt"
import "core:math"
import "core:math/linalg"
import "core:math/rand"
import rl "vendor:raylib"

WORLD_SIZE :: 320

PADDLE_WIDTH :: 50
PADDLE_HEIGHT :: 6
PADDLE_POS_Y :: 260
PADDLE_SPEED :: 200
paddle_pos_x: f32 // left corner

BALL_RADIUS :: 4
BALL_START_Y :: 160
BALL_SPEED :: 260
ball_pos: rl.Vector2 // center point
ball_dir: rl.Vector2

BLOCKS_NUM_X :: 10
BLOCKS_NUM_Y :: 8
BLOCK_PADDING_X :: 20
BLOCK_START_Y :: 40
BLOCK_HEIGHT :: 10
blocks: [BLOCKS_NUM_X][BLOCKS_NUM_Y]bool

Block_Color :: enum {
  Yellow,
  Green,
  Orange,
  Red,
}

row_colors := [BLOCKS_NUM_Y]Block_Color {
  .Red,
  .Red,
  .Yellow,
  .Yellow,
  .Green,
  .Green,
  .Orange,
  .Orange,
}

block_color_map := [Block_Color]rl.Color {
  .Yellow = {253, 249, 150, 255},
  .Green  = {180, 245, 190, 255},
  .Orange = {170, 120, 250, 255},
  .Red    = {250, 90, 85, 255},
}

started := false
game_over := false
accumulated_time: f32

score := 0
color_score_map := [Block_Color]int {
  .Orange = 2,
  .Green  = 4,
  .Yellow = 6,
  .Red    = 8,
}

restart :: proc() {
  paddle_pos_x = (WORLD_SIZE - PADDLE_WIDTH) / 2
  ball_pos = {WORLD_SIZE / 2, BALL_START_Y}
  score = 0

  for x in 0 ..< BLOCKS_NUM_X {
    for y in 0 ..< BLOCKS_NUM_Y {
      blocks[x][y] = true
    }
  }

  started = false
  game_over = false
}

reflect :: proc(dir, normal: rl.Vector2) -> rl.Vector2 {
  new_dir := linalg.reflect(dir, linalg.normalize(normal))
  return linalg.normalize(new_dir)
}

block_exists :: proc(x, y: int) -> bool {
  if x < 0 || x >= BLOCKS_NUM_X || y < 0 || y >= BLOCKS_NUM_Y {
    return false
  }
  return blocks[x][y]
}

// 坐标系：top-left origin
main :: proc() {
  rl.SetConfigFlags({.VSYNC_HINT})
  rl.InitWindow(WORLD_SIZE * 2, WORLD_SIZE * 2, "Breakout")
  rl.InitAudioDevice()
  rl.SetTargetFPS(120)

  ball_texture := rl.LoadTexture("./assets/ball.png")
  paddle_texture := rl.LoadTexture("./assets/paddle.png")

  hit_block_sound := rl.LoadSound("./assets/hit_block.wav")
  hit_paddle_sound := rl.LoadSound("./assets/hit_paddle.wav")
  game_over_sound := rl.LoadSound("./assets/game_over.wav")

  restart()

  for !rl.WindowShouldClose() {

    DT :: 1.0 / 60

    //
    // update state
    //
    paddle_rect: rl.Rectangle
    {
      if !started {
        ball_pos = {
          WORLD_SIZE / 2 + f32(math.cos(rl.GetTime() * 2) * WORLD_SIZE / 2.5),
          BALL_START_Y,
        }

        if rl.IsKeyPressed(.SPACE) {
          paddle_middle := rl.Vector2{paddle_pos_x + PADDLE_WIDTH / 2, PADDLE_POS_Y}
          ball_to_paddle := paddle_middle - ball_pos
          ball_dir = linalg.normalize0(ball_to_paddle)
          started = true
        }
      } else if game_over {
        if rl.IsKeyPressed(.SPACE) {
          restart()
        }
      } else {
        accumulated_time += rl.GetFrameTime()
      }

      for accumulated_time >= DT {
        previous_ball_pos := ball_pos
        ball_pos += ball_dir * BALL_SPEED * DT

        if ball_pos.x + BALL_RADIUS > WORLD_SIZE {
          ball_pos.x = WORLD_SIZE - BALL_RADIUS
          ball_dir = reflect(ball_dir, {-1, 0})
        }
        if ball_pos.x - BALL_RADIUS < 0 {
          ball_pos.x = BALL_RADIUS
          ball_dir = reflect(ball_dir, {1, 0})
        }

        if ball_pos.y - BALL_RADIUS < 0 {
          ball_pos.y = BALL_RADIUS
          ball_dir = reflect(ball_dir, {0, 1})
        }

        if !game_over && ball_pos.y > WORLD_SIZE + BALL_RADIUS * 6 {
          game_over = true
          rl.PlaySound(game_over_sound)
        }

        paddle_move_velocity: f32
        if rl.IsKeyDown(.LEFT) {
          paddle_move_velocity -= PADDLE_SPEED
        }
        if rl.IsKeyDown(.RIGHT) {
          paddle_move_velocity += PADDLE_SPEED
        }
        paddle_pos_x += paddle_move_velocity * DT
        paddle_pos_x = clamp(paddle_pos_x, 0, WORLD_SIZE - PADDLE_WIDTH)

        paddle_rect = rl.Rectangle{paddle_pos_x, PADDLE_POS_Y, PADDLE_WIDTH, PADDLE_HEIGHT}

        if rl.CheckCollisionCircleRec(ball_pos, BALL_RADIUS, paddle_rect) {
          collision_normal: rl.Vector2

          if previous_ball_pos.y < paddle_rect.y {
            collision_normal += {0, -1}
            ball_pos.y = paddle_rect.y - BALL_RADIUS
          }
          if previous_ball_pos.y > paddle_rect.y + paddle_rect.height {
            collision_normal += {0, 1}
            ball_pos.y = paddle_rect.y + PADDLE_HEIGHT + BALL_RADIUS
          }
          if previous_ball_pos.x < paddle_rect.x {
            collision_normal += {-1, 0}
          }
          if previous_ball_pos.x > paddle_rect.x + paddle_rect.width {
            collision_normal += {1, 0}
          }

          if collision_normal != 0 {
            ball_dir = reflect(ball_dir, collision_normal)
          }

          rl.PlaySound(hit_paddle_sound)
        }

        outer: for x in 0 ..< BLOCKS_NUM_X {
          for y in 0 ..< BLOCKS_NUM_Y {
            if !blocks[x][y] {
              continue
            }

            block_rect := calc_block_rect(x, y)

            if rl.CheckCollisionCircleRec(ball_pos, BALL_RADIUS, block_rect) {
              collision_normal: rl.Vector2

              if previous_ball_pos.y < block_rect.y {
                collision_normal += {0, 1}
              }
              if previous_ball_pos.y > block_rect.y + block_rect.height {
                collision_normal += {0, -1}
              }
              if previous_ball_pos.x < block_rect.x {
                collision_normal += {-1, 0}
              }
              if previous_ball_pos.x > block_rect.x + block_rect.width {
                collision_normal += {1, 0}
              }

              if block_exists(x + int(collision_normal.x), y) {
                collision_normal.x = 0
              }
              if block_exists(x, y + int(collision_normal.y)) {
                collision_normal.y = 0
              }

              if collision_normal != 0 {
                ball_dir = reflect(ball_dir, collision_normal)
              }

              blocks[x][y] = false
              score += color_score_map[row_colors[y]]

              rl.SetSoundPitch(hit_block_sound, rand.float32_range(0.8, 1.2))
              rl.PlaySound(hit_block_sound)

              // only destroys one block per frame
              break outer
            }
          }
        }

        accumulated_time -= DT
      }
    }

    //
    // drawing
    //
    {
      rl.BeginDrawing()
      rl.ClearBackground({150, 190, 220, 255})
      camera := rl.Camera2D {
        zoom = f32(rl.GetScreenHeight() / WORLD_SIZE),
      }
      rl.BeginMode2D(camera)

      PADDLE_COLOR :: rl.Color{50, 150, 90, 255}
      BALL_COLOR :: rl.Color{150, 50, 90, 255}

      // rl.DrawRectangleRec(paddle_rect, PADDLE_COLOR)
      rl.DrawTextureV(paddle_texture, {paddle_pos_x, PADDLE_POS_Y}, rl.WHITE)
      rl.DrawTextureV(ball_texture, ball_pos - {BALL_RADIUS, BALL_RADIUS}, rl.WHITE)

      // rl.DrawCircleV(ball_pos, BALL_RADIUS, BALL_COLOR)

      for x in 0 ..< BLOCKS_NUM_X {
        for y in 0 ..< BLOCKS_NUM_Y {
          if blocks[x][y] == false {
            continue
          }
          block_rect := calc_block_rect(x, y)

          rl.DrawRectangleRec(block_rect, block_color_map[row_colors[y]])

          top_left := rl.Vector2{block_rect.x, block_rect.y}
          top_right := rl.Vector2{block_rect.x + block_rect.width, block_rect.y}
          bottom_left := rl.Vector2{block_rect.x, block_rect.y + block_rect.height}
          bottom_right := rl.Vector2 {
            block_rect.x + block_rect.width,
            block_rect.y + block_rect.height,
          }

          line_thick: f32 = 1
          rl.DrawLineEx(top_left, top_right, 1, {255, 255, 150, 100})
          rl.DrawLineEx(top_left, bottom_left, 1, {255, 255, 150, 100})
          rl.DrawLineEx(top_right, bottom_right, 1, {0, 0, 50, 100})
          rl.DrawLineEx(bottom_left, bottom_right, 1, {0, 0, 50, 100})
        }
      }

      score_text := fmt.ctprint(score)
      rl.DrawText(score_text, 10, 10, 10, rl.WHITE)
      rl.DrawFPS(40, 10)

      if game_over {
        game_over_text := fmt.ctprintf("Score: %v, Reset: SPACE", score)
        game_over_width := rl.MeasureText(game_over_text, 15)
        rl.DrawText(
          game_over_text,
          WORLD_SIZE / 2 - game_over_width / 2,
          BALL_START_Y - 30,
          15,
          rl.WHITE,
        )
      }

      if !started {
        start_text := fmt.ctprint("start: SPACE")
        start_width := rl.MeasureText(start_text, 15)
        rl.DrawText(start_text, WORLD_SIZE / 2 - start_width / 2, BALL_START_Y - 30, 15, rl.WHITE)

      }

      rl.EndMode2D()
      rl.EndDrawing()
      free_all(context.temp_allocator)
    }
  }

  rl.CloseWindow()
  rl.CloseAudioDevice()
}

calc_block_rect :: proc(x, y: int) -> rl.Rectangle {
  w := (WORLD_SIZE - BLOCK_PADDING_X * 2) / BLOCKS_NUM_X
  return {
    f32(BLOCK_PADDING_X + x * w),
    f32(BLOCK_START_Y + y * BLOCK_HEIGHT),
    f32(w),
    BLOCK_HEIGHT,
  }

}
