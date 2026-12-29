extends Node3D
## 可互動的點。只負責位置、說明與觸發，做什麼由 field.gd 決定。

signal used(id: String)

var object_id := ""
var caption := ""
var verb := "互動"
var event_name := "chapter"
var collected := false
var enabled := true
var reach := 3.0


func interact() -> void:
	if enabled: used.emit(object_id)
