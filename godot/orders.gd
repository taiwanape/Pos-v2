extends RefCounted

const SAVE_PATH = "user://wujie-pos-orders.json"

var orders: Array = []
var next_id := 1
var queue_date := ""
var queue_number := 0
var load_error := ""

func load_saved() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not data is Dictionary or not data.get("orders") is Array:
		load_error = "讀不到訂單紀錄，請先備份原存檔。"
		return
	orders = data.orders
	next_id = int(data.get("next_id", 1))
	queue_date = str(data.get("queue_date", ""))
	queue_number = int(data.get("queue_number", 0))

func save_order(items: Array, dining: String, total: int, cash: int, editing_id: int) -> Dictionary:
	if not load_error.is_empty():
		return {"error": load_error}
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		return {"error": "這個瀏覽器無法保存訂單。請使用一般瀏覽視窗。"}
	var date := Time.get_date_string_from_system()
	var time := Time.get_time_string_from_system()
	var updated := orders.duplicate()
	var position := -1
	var receipt: Dictionary
	var queue := queue_number + 1 if date == queue_date else 1
	if editing_id > 0:
		for index in range(orders.size()):
			if int(orders[index].id) == editing_id:
				position = index
				break
		if position == -1:
			return {"error": "找不到要修改的訂單。"}
		receipt = orders[position].duplicate()
	else:
		receipt = {"id": next_id, "queue": queue, "date": date, "time": time}
	receipt.merge({
		"items": items.duplicate(true), "dining": dining,
		"total": total, "cash": cash, "change": cash - total,
	}, true)
	if position >= 0:
		updated[position] = receipt
		queue = queue_number
	else:
		updated.push_front(receipt)
	var following_id := next_id if position >= 0 else next_id + 1
	var following_date := queue_date if position >= 0 else date
	var temp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return {"error": "無法寫入訂單。請檢查儲存空間。"}
	file.store_string(JSON.stringify({
		"orders": updated, "next_id": following_id,
		"queue_date": following_date, "queue_number": queue,
	}))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK or DirAccess.rename_absolute(temp, SAVE_PATH) != OK:
		return {"error": "訂單未儲存，餐點仍在明細中。"}
	orders = updated
	next_id = following_id
	queue_date = following_date
	queue_number = queue
	if OS.has_feature("web"):
		JavaScriptBridge.force_fs_sync()
	return receipt

func csv() -> String:
	var content := "\uFEFF日期,時間,取餐號,系統單號,內用外帶,總計,收現,找零,餐點\r\n"
	for order in orders:
		var items := PackedStringArray()
		for item in order.items:
			items.append("%s × %d" % [item.name, item.quantity])
		content += "%s,%s,%03d,%d,%s,%d,%d,%d,\"%s\"\r\n" % [
			order.date, order.time, order.queue, order.id, order.dining,
			order.total, order.cash, order.change, " / ".join(items).replace("\"", "\"\""),
		]
	return content
