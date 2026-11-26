extends GutTest
## Art.path: si hay una versión pintada (.png) al lado del .svg, se usa esa.

func test_svg_without_painted_version_stays_svg() -> void:
	assert_eq(Art.path("res://test/fixtures/art/solo_vector.svg"), "res://test/fixtures/art/solo_vector.svg")


func test_painted_png_wins_over_svg() -> void:
	assert_eq(Art.path("res://test/fixtures/art/pintada.svg"), "res://test/fixtures/art/pintada.png")


func test_non_svg_paths_pass_through() -> void:
	assert_eq(Art.path("res://art/ui/x.png"), "res://art/ui/x.png")
	assert_eq(Art.path(""), "")
