extends SceneTree
## Draws the bloody fist on the main menu, cartoon fashion: flat colours, hard shadows, ink lines.
## tools/bake.sh art; with "-- file.png" it only makes a picture to look at. The dripping is done by scripts/fist.gd.
const SIZE := 1000
const ARM := "M318 -80 C300 40 306 150 344 250 C372 326 396 380 402 436 C404 482 378 512 352 552 C330 588 322 630 326 690 L372 740 L700 750 C760 720 790 660 780 604 C768 546 716 512 672 482 C642 460 632 430 640 390 C658 310 712 230 726 130 C734 60 728 -10 716 -80 Z"
const BOX := [[322, 424, 574, 840], [424, 528, 578, 878], [528, 636, 580, 892], [636, 752, 590, 872]]   # of each finger: left, right, tip, knuckle
const THUMB := "M694 470 C756 492 808 545 812 606 C814 660 784 694 736 704 C690 714 640 730 592 742 C548 752 510 738 504 706 C498 672 524 652 562 644 C606 634 646 626 664 602 C682 574 674 530 664 486 Z"
var s := ""

func path(d: String, fill: String, more := "") -> void:
	s += '<path d="%s" fill="%s" %s/>\n' % [d, fill, more]

func finger(i: int) -> String:
	## Folded: the tip rests in the palm, the big knuckle is at the bottom.
	var a: float = BOX[i][0] + 3
	var b: float = BOX[i][1] - 3
	var t: float = BOX[i][2]
	var e: float = BOX[i][3]
	var out := ""
	for q in [["M", a + 4, t + 44], ["C", a + 6, t - 10], ["", b - 6, t - 10], ["", b - 4, t + 44], ["C", b, t + 80], ["", b - 5, t + 98], ["", b - 5, t + 112], ["C", b + 3, t + 140], ["", b + 4, e - 80], ["", b + 2, e - 48],
			["C", b, e - 14], ["", b - 18, e], ["", b - 36, e], ["L", a + 34, e - 3], ["C", a + 16, e - 4], ["", a, e - 18], ["", a - 2, e - 50], ["C", a - 4, e - 80], ["", a - 3, t + 140], ["", a + 5, t + 112], ["C", a + 5, t + 98], ["", a, t + 80], ["", a + 4, t + 44]]:
		out += "%s %.1f %.1f " % q
	return out + "Z"

func ink(p: Array, w := 9.0, col := "#12060a") -> void:
	## A pen line along a curve through the points, thin at both ends.
	var l := PackedVector2Array()
	for i in p.size() - 1:
		var a: Vector2 = p[i]
		var b: Vector2 = p[i + 1]
		for k in 12: l.append(a.cubic_interpolate(b, p[maxi(0, i - 1)], p[mini(p.size() - 1, i + 2)], k / 12.0))
	l.append(p[-1])
	var one := []
	var two := []
	for i in l.size():
		var n := (l[mini(i + 1, l.size() - 1)] - l[maxi(i - 1, 0)]).normalized().orthogonal() * w / 2 * (0.12 + 0.88 * sin(PI * pow(float(i) / (l.size() - 1), 0.8)))
		one.append(l[i] + n)
		two.push_front(l[i] - n)
	var d := ""
	for v: Vector2 in one + two: d += ("M" if d == "" else "L") + "%.1f %.1f " % [v.x, v.y]
	path(d + "Z", col)

func inside(id: String, f: Callable) -> void:
	s += '<g clip-path="url(#%s)">\n' % id
	f.call()
	s += "</g>\n"

func picture() -> String:
	s = '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 1000 1000"><defs>' % [SIZE, SIZE]
	s += '<linearGradient id="blood" x1="330" y1="0" x2="760" y2="0" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#7c0f1c"/><stop offset="0.6" stop-color="#9c1622"/><stop offset="1" stop-color="#b41d2a"/></linearGradient>'
	s += '<linearGradient id="skin" x1="300" y1="0" x2="720" y2="0" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#a88c8c"/><stop offset="1" stop-color="#dcc3ba"/></linearGradient>'
	var all := [ARM, finger(0), finger(1), finger(2), finger(3), THUMB]
	for i in all.size(): s += '<clipPath id="c%d"><path d="%s"/></clipPath>' % [i, all[i]]
	s += "</defs>\n"
	for w in [54, 42, 30, 20]:   # a glow, so the dark outline stands out from the dark menu
		for d in all: path(d, "none", 'stroke="#ff5a30" stroke-opacity="0.05" stroke-width="%d" stroke-linejoin="round"' % w)
	for d in all: path(d, "#12060a", 'stroke="#12060a" stroke-width="17" stroke-linejoin="round"')
	path(ARM, "url(#blood)")
	inside("c0", func():
		# Bare skin above, with the blood reaching up in tongues
		path("M240 -80 H760 V96 C748 120 742 176 728 236 C722 262 706 262 704 236 C700 190 694 150 676 132 C660 116 646 126 640 150 C634 176 622 178 616 152 C608 112 600 72 580 62 C560 54 550 84 546 126 C542 180 534 232 518 236 C502 238 500 196 494 158 C488 124 474 104 456 110 C440 116 438 150 430 196 C424 236 408 300 392 300 C376 298 382 250 372 206 C362 166 340 140 322 146 C306 152 300 120 240 110 Z", "url(#skin)")
		path("M240 -80 H392 C380 0 388 70 404 130 C412 170 416 210 404 262 C396 300 380 300 380 262 C380 220 366 160 330 146 L240 140 Z", "#7d6468", 'fill-opacity="0.75"')
		for b in [[470, 40, 13, 24], [604, 14, 10, 18], [668, 66, 9, 17], [424, 60, 8, 15], [520, -2, 9, 12], [690, 20, 6, 10]]:
			path("M%d %d c%d 0 %d %d 0 %d c-%d 0 -%d -%d 0 -%d Z" % [b[0], b[1], b[2], b[2], b[3] * 2, b[3] * 2, b[2], b[2], b[3] * 2, b[3] * 2], "#9c1622")
		# Shadow down the left side, light on the right
		path("M240 130 C330 170 400 300 430 400 C450 470 430 520 408 570 C396 610 398 660 420 760 L280 830 L290 560 L370 440 Z", "#540a18", 'fill-opacity="0.85"')
		path("M740 -80 C746 20 742 100 728 160 C708 250 676 310 662 390 C654 432 662 458 686 482 L652 484 C626 456 618 424 628 384 C644 306 690 220 700 120 C706 50 702 -10 694 -80 Z", "#e2495a")
		path("M716 -80 C728 20 726 90 714 150 C696 236 664 304 650 390 C648 400 643 400 645 386 C660 300 696 220 706 130 C712 60 708 -10 702 -80 Z", "#ffb3a6")
		path("M470 330 C492 390 500 430 496 500 C486 450 474 400 462 340 Z", "#c22f3e", 'fill-opacity="0.8"')
		path("M560 480 C610 500 650 530 660 580 C630 550 590 520 552 500 Z", "#c22f3e", 'fill-opacity="0.75"'))
	inside("c0", func(): path("M356 640 C366 572 410 552 470 548 C560 540 640 552 680 580 V700 H356 Z", "#3d0612"))   # the hollow of the palm
	for i in 4:
		var x: float = BOX[i][0]
		var w: float = BOX[i][1] - x
		var t: float = BOX[i][2]
		var e: float = BOX[i][3]
		path(finger(i), "#12060a", 'stroke="#12060a" stroke-width="11" stroke-linejoin="round"')
		path(finger(i), "url(#blood)")
		inside("c%d" % (i + 1), func():
			# a shadow down the left side that runs out over the knuckle; no light panel with a rim, that looks like a nail
			path("M%f %f H%f C%f %f %f %f %f %f C%f %f %f %f %f %f L%f %f V%f H%f Z" % [x - 20, t - 20, x + w * 0.22, x + w * 0.10, t + 40, x + w * 0.12, t + 90, x + w * 0.34, t + 122, x + w * 0.16, t + 170, x + w * 0.22, e - 70, x + w * 0.52, e - 6, x + w * 0.6, e + 30, e + 30, x - 20], "#540a18", 'fill-opacity="0.85"')
			path("M%f %f C%f %f %f %f %f %f V%f C%f %f %f %f %f %f Z" % [x - 10, t + 98, x + w * 0.3, t + 118, x + w * 0.7, t + 118, x + w + 10, t + 98, t + 122, x + w * 0.7, t + 146, x + w * 0.4, t + 146, x - 10, t + 130], "#540a18", 'fill-opacity="0.8"')
			# light along the right side
			path("M%f %f C%f %f %f %f %f %f C%f %f %f %f %f %f Z" % [x + w * 0.80, t + 150, x + w * 0.92, t + 170, x + w * 0.94, e - 70, x + w * 0.82, e - 34, x + w * 0.86, e - 70, x + w * 0.84, t + 180, x + w * 0.80, t + 150], "#d9404f")
			if i > 1: path("M%f 600 H%f V%f L%f %f Z" % [x - 20, x + w + 20, 742 - (i - 2) * 26, x - 20, 772 - (i - 2) * 26], "#3d0612", 'fill-opacity="0.7"'))   # shadow of the thumb
		ink([Vector2(x + 5, t + 104), Vector2(x + w * 0.35, t + 118), Vector2(x + w * 0.68, t + 118), Vector2(x + w - 6, t + 102)], 8)
		ink([Vector2(x + w * 0.24, t + 130), Vector2(x + w * 0.46, t + 135), Vector2(x + w * 0.7, t + 130)], 5)
		ink([Vector2(x + w * 0.36, e - 84), Vector2(x + w * 0.56, e - 92), Vector2(x + w * 0.78, e - 86)], 5)   # wrinkles over the knuckle
		ink([Vector2(x + w * 0.42, e - 72), Vector2(x + w * 0.56, e - 77), Vector2(x + w * 0.70, e - 73)], 4)
		# The nail, on the tip where it rests in the palm
		var l := x + w * 0.21
		var r := x + w * 0.79
		path("M%f %f C%f %f %f %f %f %f C%f %f %f %f %f %f C%f %f %f %f %f %f C%f %f %f %f %f %f Z" % [l, t + 30, l + 2, t + 6, r - 2, t + 6, r, t + 30, r + 1, t + 46, r - 2, t + 62, r - 12, t + 68, r - 22, t + 73, l + 22, t + 73, l + 12, t + 68, l + 2, t + 62, l - 1, t + 46, l, t + 30], "#e3ab8c", 'stroke="#12060a" stroke-width="6"')
		path("M%f %f C%f %f %f %f %f %f C%f %f %f %f %f %f Z" % [r - 20, t + 20, r - 8, t + 22, r - 6, t + 36, r - 9, t + 54, r - 14, t + 44, r - 14, t + 32, r - 20, t + 20], "#ffe6d3")
	path(THUMB, "#12060a", 'stroke="#12060a" stroke-width="15" stroke-linejoin="round"')
	path(THUMB, "url(#blood)")
	inside("c5", func():
		path("M640 440 C694 500 724 556 706 606 C690 652 640 672 588 690 C550 702 520 700 490 690 V770 H640 C720 750 800 720 830 660 L812 640 C786 682 742 690 716 680 C752 620 744 530 690 466 Z", "#540a18", 'fill-opacity="0.85"')
		path("M700 470 C764 500 810 552 812 612 C810 636 802 656 790 672 L772 660 C788 620 784 576 754 538 C736 514 714 496 690 482 Z", "#e2495a")
		path("M746 512 C778 540 796 574 796 610 C796 628 788 628 786 610 C782 578 766 550 740 526 Z", "#ffb3a6")
		path("M576 650 C616 640 648 632 664 612 C674 618 660 640 634 652 C612 662 590 666 572 666 Z", "#e2495a")
		# Thumbnail
		path("M516 696 C518 676 540 664 564 662 C578 662 586 670 586 684 C584 702 570 714 548 718 C530 720 516 712 516 696 Z", "#e3ab8c", 'stroke="#12060a" stroke-width="6"')
		path("M530 690 C536 678 552 670 568 671 C560 680 544 684 534 696 Z", "#ffe0d8"))
	path("M640 450 L680 464 L708 488 L694 524 L676 532 L650 516 Z", "#a51925")
	path("M648 446 L690 468 L716 486 L704 498 L676 478 L648 462 Z", "#e2495a")
	# Ink
	ink([Vector2(662, 488), Vector2(672, 530), Vector2(672, 576), Vector2(652, 614)], 17)
	ink([Vector2(664, 634), Vector2(680, 654), Vector2(678, 684)], 8)   # joint of the thumb
	ink([Vector2(686, 626), Vector2(702, 650), Vector2(700, 682)], 8)
	ink([Vector2(596, 668), Vector2(603, 684), Vector2(598, 702)], 5)
	ink([Vector2(346, 556), Vector2(400, 536), Vector2(460, 536), Vector2(520, 548)], 9)      # folds of the palm
	ink([Vector2(500, 530), Vector2(560, 512), Vector2(610, 526), Vector2(644, 556)], 8)
	ink([Vector2(418, 440), Vector2(470, 458), Vector2(530, 456)], 8)                          # wrist
	ink([Vector2(414, 466), Vector2(450, 478), Vector2(494, 478)], 6)
	ink([Vector2(500, 250), Vector2(508, 330), Vector2(520, 420)], 8)                          # sinews
	ink([Vector2(548, 290), Vector2(548, 350), Vector2(554, 410)], 7)
	ink([Vector2(372, 270), Vector2(406, 330), Vector2(428, 390)], 7)
	return s + "</svg>"

func _init() -> void:
	var i := Image.new()
	i.load_svg_from_string(picture(), 1.3)
	var a := OS.get_cmdline_user_args()
	if a.size() > 0 and a[0].ends_with(".png"):
		var bg := Image.create(i.get_width(), i.get_height(), false, Image.FORMAT_RGBA8)
		bg.fill(Color(0.07, 0.02, 0.025))
		i.convert(Image.FORMAT_RGBA8)
		bg.blend_rect(i, Rect2i(Vector2i.ZERO, i.get_size()), Vector2i.ZERO)
		bg.save_png(a[0])
	else:
		i.fix_alpha_edges()
		i.generate_mipmaps()
		var t := PortableCompressedTexture2D.new()
		t.keep_compressed_buffer = true   # otherwise nothing is left to save
		t.create_from_image(i, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		DirAccess.make_dir_recursive_absolute("res://assets/ui")
		ResourceSaver.save(t, "res://assets/ui/fist.res")
	quit()
