package main

import "./ts"
import "./tsjson"

import "core:fmt"

main :: proc() {
  parser := ts.ts_parser_new()
  defer ts.ts_parser_delete(parser)

  // Set the parser's language (JSON in this case).
  ts.ts_parser_set_language(parser, tsjson.tree_sitter_json())

  // Build a syntax tree based on source code stored in a string.
  source_code: cstring = `[1, null, {"age": 30}]`
  tree := ts.ts_parser_parse_string(parser, nil, source_code, u32(len(source_code)))
  defer ts.ts_tree_delete(tree)

  // Get the root node of the syntax tree.
  root_node := ts.ts_tree_root_node(tree)

  // Get some child nodes.
  array_node := ts.ts_node_named_child(root_node, 0)
  number_node := ts.ts_node_named_child(array_node, 0)

  fmt.println("root node type:", ts.ts_node_type(root_node))
  fmt.println("array node type:", ts.ts_node_type(array_node))
  fmt.println("number node type:", ts.ts_node_type(number_node))

  // Check that the nodes have the expected types.
  // assert(strcmp(ts_node_type(root_node), "document") == 0)
  // assert(strcmp(ts_node_type(array_node), "array") == 0)
  // assert(strcmp(ts_node_type(number_node), "number") == 0)

  // Check that the nodes have the expected child counts.
  assert(ts.ts_node_child_count(root_node) == 1)
  // assert(ts.ts_node_child_count(array_node) == 5)
  assert(ts.ts_node_named_child_count(array_node) == 3)
  assert(ts.ts_node_child_count(number_node) == 0)

  // // Print the syntax tree as an S-expression.
  str := ts.ts_node_string(root_node)
  fmt.println("syntax tree:", str)
  delete(str)
}
