extends SceneTree
## Hafif test çalıştırıcı (gdUnit4 kurulana kadar). tests/unit altındaki *_test.gd
## dosyalarındaki test_* fonksiyonlarını çalıştırır.
## Çalıştırma: godot --headless --path . -s tests/run_tests.gd

var failures := 0
var passed := 0


func _init() -> void:
	var files: Array[String] = []
	_collect("res://tests/unit", files)
	for f in files:
		var scr: GDScript = load(f)
		for m in scr.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			var inst = scr.new()
			inst.set_meta("runner", self)
			var before := failures
			inst.call(name)
			if failures == before:
				passed += 1
				print("  ok   %s::%s" % [f.get_file(), name])
			else:
				print("  FAIL %s::%s" % [f.get_file(), name])
	print("\n%d geçti, %d başarısız" % [passed, failures])
	quit(1 if failures > 0 else 0)


func _collect(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for sub in d.get_directories():
		_collect(dir + "/" + sub, out)
	for f in d.get_files():
		if f.ends_with("_test.gd"):
			out.append(dir + "/" + f)


## Test dosyalarının kullandığı doğrulama.
func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		printerr("    ✗ " + msg)
