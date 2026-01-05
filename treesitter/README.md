# Treesitter

- install https://github.com/karl-zylinski/odin-c-bindgen
- compile tree-sitter and put `libtree-sitter.a` into `ts` dir
- compile tree-sitter-json and put `libtree-sitter-json.a` into `tsjson` dir
- generate bindings: `cd ts && bindgen .`
- run main.odin
