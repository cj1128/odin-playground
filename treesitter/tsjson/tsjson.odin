package tsjson

import "../ts"

foreign import lib "libtree-sitter-json.a"

foreign lib {
  tree_sitter_json :: proc() -> ^ts.TSLanguage ---
}
