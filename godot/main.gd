extends Control

const Store = preload("res://orders.gd")
const PAPER := Color("#f7f3e9")
const WHITE := Color("#fffcf6")
const INK := Color("#232e27")
const MUTED := Color("#59635a")
const FOREST := Color("#214b3b")
const MOSS := Color("#e0eadc")
const LINE := Color("#ddd9c9")
const RUST := Color("#a23a29")
const CATEGORIES := ["全部", "煎類", "麵與羹", "湯品", "小吃"]
const GROUPS := [[1, 2, 3, 4], [5, 6, 9, 10, 11, 12, 13, 19, 20, 21], [14, 15, 16], [7, 8, 17, 18]]
# Crop around bowls photographed with extra table space, matching the other thumbnails.
const BOWL_CROPS := {
	6: Rect2(55, 79, 216, 144),
	10: Rect2(46, 92, 228, 152),
	13: Rect2(29, 76, 255, 170),
	21: Rect2(55, 79, 216, 144),
}

var store := Store.new()
var menu: Array = []
var lookup := {}
var menu_cards := {}
var menu_photos := {}
var menu_voice := {}
var voice_player: AudioStreamPlayer
var browser_voice: JavaScriptObject
var cart: Array[Dictionary] = []
var selected_line := -1
var strong_font: FontVariation
var dining := "外帶"
var cash := ""
var editing_id := 0
var filter := 0
var menu_columns := 0
var menu_photo_size := Vector2(3, 2)
var compact := false
var title: Label
var split: BoxContainer
var frame: MarginContainer
var filters: HBoxContainer
var catalog: GridContainer
var quantity_caption: Label
var quantity_keys: GridContainer
var cart_rows: VBoxContainer
var cart_scroll: ScrollContainer
var total_label: Label
var order_label: Label
var cash_button: Button
var checkout_button: Button
var catalog_panel: VBoxContainer
var hero: TextureRect
var takeout_button: Button
var dine_in_button: Button
var edit_cancel: Button
var shade: ColorRect
var dialog_body: VBoxContainer

func _ready() -> void:
	if OS.has_feature("web"):
		get_window().content_scale_factor = maxf(DisplayServer.screen_get_scale(), 1.0)
	menu = JSON.parse_string(FileAccess.get_file_as_string("res://menu.json"))
	for item in menu:
		var id := int(item.id)
		lookup[id] = item
		var voice_path := "res://assets/voice/%02d.mp3" % id
		if ResourceLoader.exists(voice_path):
			menu_voice[id] = load(voice_path)
		var image: Texture2D = load("res://assets/menu/%02d.jpg" % id)
		if BOWL_CROPS.has(id):
			var crop := AtlasTexture.new()
			crop.atlas = image
			crop.region = BOWL_CROPS[id]
			crop.filter_clip = true
			menu_photos[id] = crop
		else:
			menu_photos[id] = image
	voice_player = AudioStreamPlayer.new()
	add_child(voice_player)
	if OS.has_feature("web"):
		JavaScriptBridge.eval(FileAccess.get_file_as_string("res://menu-voice.js"), true)
		browser_voice = JavaScriptBridge.get_interface("wujieMenuVoice")
	store.load_saved()
	var ui_theme := Theme.new()
	var base_font := preload("res://assets/NotoSansTC.ttf")
	var weight := TextServerManager.get_primary_interface().name_to_tag("wght")
	var medium := FontVariation.new()
	medium.base_font = base_font
	medium.variation_opentype = {weight: 500}
	strong_font = FontVariation.new()
	strong_font.base_font = base_font
	strong_font.variation_opentype = {weight: 700}
	ui_theme.default_font = medium
	ui_theme.default_font_size = 15
	theme = ui_theme
	var backdrop := ColorRect.new()
	backdrop.color = PAPER
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	frame = MarginContainer.new()
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stack := column(4)
	frame.add_child(stack)
	var header := row(9)
	stack.add_child(header)
	var mark := panel(RUST, RUST, 8, 5)
	var mark_label := label("五結", 15, WHITE)
	mark_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mark.add_child(mark_label)
	header.add_child(mark)
	title = label("五結大腸麵線", 24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	header.add_child(button("購買紀錄", show_history))
	split = BoxContainer.new()
	split.add_theme_constant_override("separation", 8)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(split)
	build_catalog()
	build_cart()
	resized.connect(reflow)
	reflow()
	render_cart()
	if not store.load_error.is_empty():
		show_notice("訂單讀取失敗", store.load_error)
	if "--pos-layout-check" in OS.get_cmdline_user_args():
		call_deferred("check_layouts")

func build_catalog() -> void:
	var board := column(4)
	catalog_panel = board
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_stretch_ratio = 1.5
	split.add_child(board)
	hero = TextureRect.new()
	hero.texture = preload("res://assets/wujie-menu-hero.jpg")
	hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(hero)
	var scroll_filters := ScrollContainer.new()
	scroll_filters.scroll_deadzone = 10
	scroll_filters.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll_filters.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	board.add_child(scroll_filters)
	filters = row(5)
	scroll_filters.add_child(filters)
	var scroll := ScrollContainer.new()
	scroll.scroll_deadzone = 10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_child(scroll)
	catalog = GridContainer.new()
	catalog.add_theme_constant_override("h_separation", 6)
	catalog.add_theme_constant_override("v_separation", 4)
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(catalog)
	catalog.resized.connect(update_menu_photo_size)
	var quantity_bar := column(3)
	board.add_child(quantity_bar)
	quantity_caption = label("", 14, FOREST)
	quantity_bar.add_child(quantity_caption)
	quantity_keys = GridContainer.new()
	quantity_keys.columns = 5
	quantity_keys.add_theme_constant_override("h_separation", 4)
	quantity_keys.add_theme_constant_override("v_separation", 4)
	quantity_bar.add_child(quantity_keys)
	for amount in range(1, 11):
		var key := button(str(amount), set_quantity.bind(amount))
		key.accessibility_name = "改為 %d 份" % amount
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quantity_keys.add_child(key)
	board.resized.connect(update_quantity_columns)
	render_menu()

func build_cart() -> void:
	var outer := panel(WHITE, LINE, 11, 8)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(outer)
	var order := column(6)
	outer.add_child(order)
	var heading := row(4)
	order.add_child(heading)
	order_label = label("本筆訂單", 17)
	order_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(order_label)
	takeout_button = button("外帶", func(): set_dining("外帶"))
	dine_in_button = button("內用", func(): set_dining("內用"))
	heading.add_child(takeout_button)
	heading.add_child(dine_in_button)
	edit_cancel = button("清空", confirm_clear)
	heading.add_child(edit_cancel)
	cart_scroll = ScrollContainer.new()
	cart_scroll.scroll_deadzone = 10
	cart_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cart_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	order.add_child(cart_scroll)
	cart_rows = column(4)
	cart_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_scroll.add_child(cart_rows)
	var amounts := row(6)
	order.add_child(amounts)
	total_label = label("", 21, FOREST)
	total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	amounts.add_child(total_label)
	cash_button = button("輸入現金", show_cash)
	amounts.add_child(cash_button)
	checkout_button = button("結帳", checkout, true)
	order.add_child(checkout_button)

func reflow() -> void:
	compact = size.x < 650
	split.vertical = compact
	catalog_panel.size_flags_stretch_ratio = 1.0 if compact else 1.5
	hero.visible = size.y >= (500 if compact else 575)
	hero.custom_minimum_size.y = 22 if compact else 40
	for side in ["top", "left", "bottom", "right"]:
		frame.add_theme_constant_override("margin_" + side, 7 if compact else 10)
	title.add_theme_font_size_override("font_size", 20 if compact else 24)
	total_label.add_theme_font_size_override("font_size", 23 if compact else 29)
	var columns := 3 if compact or size.x < 1050 else 4
	if menu_columns != columns:
		menu_columns = columns
		catalog.columns = columns
		update_menu_column_fill()
		update_menu_photo_size()

func update_quantity_columns() -> void:
	# Keep the numeric targets at least 44 points wide, even on small screens.
	quantity_keys.columns = 10 if catalog_panel.size.x >= 476 else 5

func update_menu_column_fill() -> void:
	while catalog.get_child_count() > menu_cards.size():
		var spacer := catalog.get_child(catalog.get_child_count() - 1)
		catalog.remove_child(spacer)
		spacer.queue_free()
	for index in range(menu_cards.size(), catalog.columns):
		var spacer := Control.new()
		spacer.custom_minimum_size.x = 44
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		catalog.add_child(spacer)

func update_menu_photo_size() -> void:
	var gap_width := catalog.get_theme_constant("h_separation") * (catalog.columns - 1)
	var usable_width := (catalog.size.x - gap_width) / catalog.columns - 8
	# Whole multiples of 3 and 2 keep each photo the same pixel size.
	var units := maxf(1, floorf(usable_width * 0.60 / 3.0))
	var desired := Vector2(3, 2) * units
	if desired == menu_photo_size:
		return
	menu_photo_size = desired
	for entry in menu_cards.values():
		size_menu_card(entry.card, entry.photo)

func size_menu_card(card: Button, photo: TextureRect) -> void:
	photo.custom_minimum_size = menu_photo_size
	card.custom_minimum_size.y = menu_photo_size.y + 56

func render_menu() -> void:
	clear_children(filters)
	clear_children(catalog)
	menu_cards.clear()
	for index in range(CATEGORIES.size()):
		filters.add_child(button(CATEGORIES[index], select_category.bind(index), index == filter))
	for item in menu:
		if filter > 0 and int(item.id) not in GROUPS[filter - 1]:
			continue
		var id := int(item.id)
		var card := button("", add_item.bind(id))
		card.accessibility_name = "%s，%d 元" % [item.name, item.price]
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var content := column(2)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(content)
		content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content.offset_left = 4
		content.offset_right = -4
		content.offset_top = 4
		content.offset_bottom = -4
		var photo := TextureRect.new()
		photo.texture = menu_photos[id]
		photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		photo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(photo)
		size_menu_card(card, photo)
		var item_name := label(item.name, 15)
		item_name.add_theme_font_override("font", strong_font)
		item_name.clip_text = true
		content.add_child(item_name)
		var price := label("$%d" % item.price, 16, FOREST)
		content.add_child(price)
		menu_cards[id] = {"card": card, "price": price, "amount": int(item.price), "photo": photo}
		catalog.add_child(card)
	update_menu_column_fill()
	update_menu_counts()

func select_category(index: int) -> void:
	filter = index
	render_menu()
	(catalog.get_parent() as ScrollContainer).scroll_vertical = 0

func add_item(id: int) -> void:
	if menu_voice.has(id):
		play_item_name(id, menu_voice[id])
	for index in range(cart.size()):
		var line := cart[index]
		if int(line.id) == id and not line.egg:
			line.quantity += 1
			select_cart_line(index)
			return
	cart.append({"id": id, "egg": false, "quantity": 1})
	select_cart_line(cart.size() - 1)

func play_item_name(id: int, clip: AudioStreamMP3) -> void:
	if browser_voice != null:
		browser_voice.play(id, Marshalls.raw_to_base64(clip.data))
		return
	voice_player.stop()
	voice_player.stream = clip
	voice_player.play()

func select_cart_line(index: int) -> void:
	selected_line = index
	render_cart()
	scroll_to_selected_line.call_deferred()

func scroll_to_selected_line() -> void:
	if selected_line >= 0:
		cart_scroll.ensure_control_visible(cart_rows.get_child(selected_line))

func set_quantity(amount: int) -> void:
	if selected_line < 0:
		return
	cart[selected_line].quantity = amount
	render_cart()

func adjust(index: int, delta: int) -> void:
	cart[index].quantity += delta
	if cart[index].quantity == 0:
		cart.remove_at(index)
		selected_line = -1
		render_cart()
	else:
		select_cart_line(index)

func toggle_egg(index: int) -> void:
	var line := cart[index]
	var target_egg := not bool(line.egg)
	var id := int(line.id)
	line.quantity -= 1
	if line.quantity == 0:
		cart.remove_at(index)
	for candidate in range(cart.size()):
		var existing := cart[candidate]
		if int(existing.id) == id and existing.egg == target_egg:
			existing.quantity += 1
			select_cart_line(candidate)
			return
	cart.append({"id": id, "egg": target_egg, "quantity": 1})
	select_cart_line(cart.size() - 1)

func set_dining(value: String) -> void:
	dining = value
	render_cart()

func reset_cart() -> void:
	cart.clear()
	selected_line = -1
	dining = "外帶"
	cash = ""
	editing_id = 0
	render_cart()

func confirm_clear() -> void:
	if cart.is_empty() and editing_id == 0:
		return
	var body := show_dialog("清空目前明細？")
	body.add_child(button("清空明細", func(): close_dialog(); reset_cart(), true))

func render_cart() -> void:
	clear_children(cart_rows)
	update_quantity_keys()
	update_menu_counts()
	var total := 0
	order_label.text = "修改訂單" if editing_id > 0 else "本筆訂單"
	edit_cancel.text = "取消" if editing_id > 0 else "清空"
	style_button(takeout_button, dining == "外帶")
	style_button(dine_in_button, dining == "內用")
	if cart.is_empty():
		cart_rows.add_child(label("點選餐點加入明細", 14, MUTED))
	for index in range(cart.size()):
		var line := cart[index]
		var item: Dictionary = lookup[int(line.id)]
		var price := int(item.price) + (10 if line.egg else 0)
		var quantity := int(line.quantity)
		total += price * quantity
		var is_selected := index == selected_line
		var tile := panel(MOSS if is_selected else PAPER, FOREST if is_selected else LINE, 8, 5)
		tile.mouse_filter = Control.MOUSE_FILTER_PASS
		cart_rows.add_child(tile)
		var controls := row(4)
		tile.add_child(controls)
		var name_button := button("%s%s\n$%d" % [item.name, "＋蛋" if line.egg else "", price * quantity], select_cart_line.bind(index))
		name_button.flat = true
		name_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_button.clip_text = true
		name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.add_child(name_button)
		if item.get("canAddEgg", false):
			controls.add_child(button("去蛋" if line.egg else "+蛋", toggle_egg.bind(index), line.egg))
		controls.add_child(button("−", adjust.bind(index, -1)))
		controls.add_child(label(str(quantity), 15))
		controls.add_child(button("＋", adjust.bind(index, 1)))
	total_label.text = "合計  $%d" % total
	cash_button.text = "收現 $%s" % cash if not cash.is_empty() else "輸入現金"
	checkout_button.disabled = cart.is_empty()

func update_quantity_keys() -> void:
	var quantity := 0
	quantity_caption.text = "快選份數 · 先點餐點"
	if selected_line >= 0:
		var line := cart[selected_line]
		quantity = int(line.quantity)
		quantity_caption.text = "快選份數 · %s%s" % [lookup[int(line.id)].name, "＋蛋" if line.egg else ""]
	for index in range(quantity_keys.get_child_count()):
		var key := quantity_keys.get_child(index) as Button
		key.disabled = selected_line < 0
		style_button(key, index + 1 == quantity)

func update_menu_counts() -> void:
	var counts := {}
	for line in cart:
		var id := int(line.id)
		counts[id] = counts.get(id, 0) + int(line.quantity)
	for id in menu_cards:
		var entry: Dictionary = menu_cards[id]
		var quantity := int(counts.get(id, 0))
		entry.price.text = "$%d  ·  ×%d" % [entry.amount, quantity] if quantity > 0 else "$%d" % entry.amount
		var fill := MOSS if quantity > 0 else WHITE
		var border := FOREST if quantity > 0 else LINE
		entry.card.add_theme_stylebox_override("normal", style(fill, border, 8, 6))

func total_amount() -> int:
	var total := 0
	for line in cart:
		var price := int(lookup[int(line.id)].price) + (10 if line.egg else 0)
		total += price * int(line.quantity)
	return total

func show_cash() -> void:
	var body := show_dialog("收現與找零")
	var total := total_amount()
	var display := label("", 23, FOREST)
	body.add_child(display)
	var update := func():
		var change := int(cash) - total
		var detail := "找零 $%d" % change if change >= 0 else "尚差 $%d" % -change
		display.text = "收現 $%s   %s" % [cash if not cash.is_empty() else "0", detail]
		render_cart()
	update.call()
	var keys := GridContainer.new()
	keys.columns = 3
	keys.add_theme_constant_override("h_separation", 5)
	keys.add_theme_constant_override("v_separation", 5)
	body.add_child(keys)
	for key in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "清除", "0", "⌫"]:
		var key_button := button(key, cash_key.bind(key, update))
		key_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		keys.add_child(key_button)
	body.add_child(button("完成", close_dialog, true))

func cash_key(key: String, update: Callable) -> void:
	if key == "清除":
		cash = ""
	elif key == "⌫":
		cash = cash.left(-1)
	elif cash.length() < 7:
		cash = str(int(cash + key))
	update.call()

func checkout() -> void:
	if cart.is_empty() or is_instance_valid(shade):
		return
	var total := total_amount()
	var paid := total if cash.is_empty() else int(cash)
	if paid < total:
		show_notice("現金不足", "尚差 $%d，請確認收現金額。" % (total - paid))
		return
	var items := []
	for line in cart:
		var item: Dictionary = lookup[int(line.id)]
		items.append({
			"id": line.id, "egg": line.egg, "quantity": line.quantity,
			"name": item.name + ("＋蛋" if line.egg else ""),
		})
	var receipt := store.save_order(items, dining, total, paid, editing_id)
	if receipt.has("error"):
		show_notice("未完成結帳", receipt.error)
		return
	reset_cart()
	show_receipt(receipt)

func show_receipt(receipt: Dictionary, from_history := false) -> void:
	var body := show_dialog("訂單明細" if from_history else "結帳完成")
	var ticket := panel(FOREST, FOREST, 9, 6)
	body.add_child(ticket)
	var ticket_labels := column(0)
	ticket.add_child(ticket_labels)
	var queue_label := label("取餐號", 15, WHITE)
	queue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ticket_labels.add_child(queue_label)
	var queue_number := label("%03d 號" % receipt.queue, 32, WHITE)
	queue_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ticket_labels.add_child(queue_number)
	body.add_child(label("%s  ·  %s %s" % [receipt.dining, receipt.date, receipt.time], 14, MUTED))
	for item in receipt.items:
		body.add_child(label("%s × %d" % [item.name, item.quantity], 16))
	var amounts := label("合計 $%d  ·  收現 $%d  ·  找零 $%d" % [
		receipt.total, receipt.cash, receipt.change,
	], 16, FOREST)
	amounts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(amounts)
	var actions := row(6)
	var history_button := button("回購買紀錄" if from_history else "購買紀錄", show_history)
	history_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(history_button)
	actions.add_child(button("列印收據", print_receipt.bind(receipt)))
	actions.add_child(button("完成", close_dialog, true))
	body.add_child(actions)

func print_receipt(receipt: Dictionary) -> void:
	var lines := PackedStringArray(["五結大腸麵線", "%s  取餐號 %03d" % [receipt.dining, receipt.queue]])
	for item in receipt.items:
		lines.append("%s × %d" % [item.name, item.quantity])
	lines.append("合計 $%d　收現 $%d　找零 $%d" % [receipt.total, receipt.cash, receipt.change])
	var html := "<!doctype html><html lang=\"zh-Hant\"><meta charset=\"utf-8\"><title>五結點餐收據</title><style>body{font:18px sans-serif}pre{font:inherit;white-space:pre-wrap}@media print{button{display:none}}</style><pre>%s</pre><button onclick=\"window.print()\">列印</button></html>" % "\n".join(lines).xml_escape()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(html.to_utf8_buffer(), "五結收據-%03d.html" % receipt.queue, "text/html")
	else:
		var path := "user://receipt.html"
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			show_notice("無法建立收據", "請檢查儲存空間。")
			return
		file.store_string(html)
		file.close()
		OS.shell_open(ProjectSettings.globalize_path(path))

func show_history() -> void:
	var body := show_dialog("購買紀錄")
	var today := Time.get_date_string_from_system()
	var sum := 0
	var count := 0
	for receipt in store.orders:
		if receipt.date == today:
			sum += int(receipt.total)
			count += 1
	body.add_child(label("今日 %d 筆  ·  營收 $%d" % [count, sum], 19, FOREST))
	var export_button := button("匯出 CSV", export_csv)
	export_button.disabled = store.orders.is_empty()
	body.add_child(export_button)
	if store.orders.is_empty():
		body.add_child(label("目前沒有購買紀錄。", 15, MUTED))
	for receipt in store.orders:
		var actions := row(5)
		var summary := button("%03d 號   %s   $%d\n%s %s" % [
			receipt.queue, receipt.dining, receipt.total, receipt.date, receipt.time,
		], show_receipt.bind(receipt, true))
		summary.alignment = HORIZONTAL_ALIGNMENT_LEFT
		summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(summary)
		actions.add_child(button("修改", request_edit.bind(receipt)))
		body.add_child(actions)

func request_edit(receipt: Dictionary) -> void:
	if cart.is_empty():
		edit_receipt(receipt)
		return
	var body := show_dialog("切換到歷史訂單？")
	body.add_child(label("目前的點餐明細會被取代。", 15))
	body.add_child(button("載入這筆訂單", edit_receipt.bind(receipt), true))

func edit_receipt(receipt: Dictionary) -> void:
	close_dialog()
	cart.clear()
	selected_line = -1
	for item in receipt.items:
		cart.append({"id": item.id, "egg": item.egg, "quantity": int(item.quantity)})
	dining = receipt.dining
	cash = str(int(receipt.cash))
	editing_id = int(receipt.id)
	render_cart()

func export_csv() -> void:
	var name := "五結營業紀錄-" + Time.get_date_string_from_system() + ".csv"
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(store.csv().to_utf8_buffer(), name, "text/csv")
		return
	var picker := FileDialog.new()
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	picker.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	picker.current_file = name
	picker.add_filter("*.csv", "CSV")
	picker.use_native_dialog = true
	add_child(picker)
	picker.canceled.connect(picker.queue_free)
	picker.file_selected.connect(func(path):
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			show_notice("匯出失敗", "請確認資料夾可寫入。")
		else:
			file.store_string(store.csv())
			file.close()
		picker.queue_free()
	)
	picker.popup_centered_ratio(0.75)

func show_notice(heading: String, detail: String) -> void:
	var body := show_dialog(heading)
	var message := label(detail, 16)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(message)
	body.add_child(button("確定", close_dialog, true))

func show_dialog(heading: String) -> VBoxContainer:
	close_dialog()
	shade = ColorRect.new()
	shade.color = Color(0.10, 0.17, 0.13, 0.75)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shell := panel(WHITE, LINE, 13, 12)
	shell.custom_minimum_size = Vector2(minf(size.x - 16, 520), minf(size.y - 16, 465))
	center.add_child(shell)
	var layout := column(8)
	shell.add_child(layout)
	var top := row(6)
	layout.add_child(top)
	var caption := label(heading, 21, FOREST)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(caption)
	top.add_child(button("關閉", close_dialog))
	var scroll := ScrollContainer.new()
	scroll.scroll_deadzone = 10
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(scroll)
	dialog_body = column(7)
	dialog_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(dialog_body)
	top.get_child(1).grab_focus()
	return dialog_body

func close_dialog() -> void:
	if not is_instance_valid(shade):
		return
	remove_child(shade)
	shade.queue_free()
	shade = null

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_instance_valid(shade):
		close_dialog()
		get_viewport().set_input_as_handled()

func check_layouts() -> void:
	for viewport_size in [Vector2i(320, 568), Vector2i(375, 667), Vector2i(812, 375), Vector2i(1100, 740)]:
		get_window().size = viewport_size
		await get_tree().process_frame
		await get_tree().process_frame
		var checkout_rect := checkout_button.get_global_rect()
		var keys_rect := quantity_keys.get_global_rect()
		if size != Vector2(viewport_size) or cart_scroll.size.y < 60 or checkout_rect.end.y > size.y or keys_rect.end.x > size.x or keys_rect.end.y > size.y:
			push_error("POS layout does not fit %s: cart %s, checkout %s" % [viewport_size, cart_scroll.size, checkout_rect])
			get_tree().quit(1)
			return
		var expected_photo := menu_photo_size
		for category in range(CATEGORIES.size()):
			select_category(category)
			await get_tree().process_frame
			await get_tree().process_frame
			for entry in menu_cards.values():
				var photo: TextureRect = entry.photo
				if expected_photo.x * 2 != expected_photo.y * 3 or photo.size != expected_photo:
					push_error("Photo sizing at %s, category %s: expected %s but got %s" % [
						viewport_size, category, expected_photo, photo.size])
					get_tree().quit(1)
					return
		select_category(0)
		print("POS layout ", viewport_size, " → ", size, ", menu ", catalog.columns, ", cart ", cart_scroll.size)
	add_item(1)
	quantity_keys.get_child(9).pressed.emit()
	add_item(2)
	quantity_keys.get_child(2).pressed.emit()
	select_cart_line(0)
	quantity_keys.get_child(1).pressed.emit()
	toggle_egg(0)
	quantity_keys.get_child(9).pressed.emit()
	if cart[0].quantity != 1 or cart[1].quantity != 3 or cart[2].quantity != 10 or total_amount() != 1260:
		push_error("Quick quantities must replace only the selected order line.")
		get_tree().quit(1)
		return
	reset_cart()
	if not quantity_keys.get_child(9).disabled:
		push_error("Quick quantities must be disabled for an empty cart.")
		get_tree().quit(1)
		return
	voice_player.stop()
	voice_player.stream = null
	await get_tree().process_frame
	get_tree().quit()

func clear_children(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func row(spacing: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	return box

func column(spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	return box

func label(value: String, font_size: int, color: Color = INK) -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	if font_size >= 17:
		result.add_theme_font_override("font", strong_font)
	return result

func button(value: String, action: Callable, primary := false) -> Button:
	var result := Button.new()
	result.text = value
	result.custom_minimum_size = Vector2(44, 44)
	# Pass pointer events to the containing ScrollContainer so a swipe cancels the click.
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.pressed.connect(action)
	style_button(result, primary)
	return result

func style_button(control: Button, primary: bool) -> void:
	var fill := FOREST if primary else WHITE
	var border := FOREST if primary else LINE
	control.add_theme_stylebox_override("normal", style(fill, border, 8, 6))
	control.add_theme_stylebox_override("hover", style(fill.lightened(0.13) if primary else MOSS, FOREST, 8, 6))
	control.add_theme_stylebox_override("pressed", style(FOREST.darkened(0.15) if primary else MOSS.darkened(0.09), FOREST, 8, 6))
	control.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, RUST, 8, 6, 2))
	control.add_theme_stylebox_override("disabled", style(PAPER, LINE, 8, 6))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		control.add_theme_color_override(state, WHITE if primary else INK)
	control.add_theme_color_override("font_disabled_color", MUTED)

func panel(fill: Color, border: Color, radius: int, padding: int) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", style(fill, border, radius, padding))
	return result

func style(fill: Color, border: Color, radius: int, padding: int, width := 1) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = fill
	result.border_color = border
	result.set_border_width_all(width)
	result.set_corner_radius_all(radius)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		result.set_content_margin(side, padding)
	return result
