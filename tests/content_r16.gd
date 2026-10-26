extends "content_r15.gd"
## R16: meaningful hover states, gated review, physical archive return and saves.
func run() -> void:
	Engine.set_meta("seven_district_no_records",true)
	game = Main.new(); root.add_child(game)
	while not game.expansion_complete: await process_frame
	game.is_test_mode = true; game._new_game(); game.set_process(false); game.player.set_physics_process(false)
	var panel: CanvasLayer = game.investigation_panel
	for viewport: Vector2i in [Vector2i(390,844),Vector2i(320,568),Vector2i(844,390),Vector2i(1024,768)]:
		root.size = viewport; root.content_scale_size = viewport
		ready("second_help"); game.investigations.cite(0,2); game.investigations.cite(1,2); game.investigations.compare_choice(0)
		panel.show_page(); await settle(); layout("r16_locked")
		check(panel.missing_reviews() == "尚欠甲件、乙件回看","r16_concrete_lock_reason")
		var before: Dictionary = game.investigations.entry().duplicate(true)
		for b: Button in panel.surface.find_children("*","Button",true,false):
			if b.disabled and b.get_meta("original_text",b.text) in game.investigations.definition().action_choices:
				check(b.get_theme_stylebox("disabled").bg_color == Color("dfd8c9"),"r16_disabled_contrast")
				var touch := InputEventScreenTouch.new(); touch.pressed = true; b.gui_input.emit(touch); break
		await settle()
		check(game.investigations.entry() == before and panel.notice == panel.missing_reviews(),"r16_locked_touch_no_choice")
		panel.reviewed_originals = [0]; check(panel.missing_reviews() == "尚欠乙件回看","r16_specific_missing_b")
		panel.show_page(); await settle()
		check(panel.diagnostics().labels.any(func(l: Dictionary) -> bool: return l.text == "尚欠乙件回看"),"r16_visible_missing_b_updates_after_locked_tap")
		panel.reviewed_originals = [0,1]; game.investigations.choose_action(0); persisted("r16_fee")
		var branches: Array = []
		for choice: int in 3:
			game.investigations.street_choice = choice
			var result: Dictionary = game.investigations.street_result(); branches.append(result)
			check(not result.line.is_empty(),"r16_branch_reaction")
		check(branches[0].line != branches[1].line and branches[1].payment != branches[0].payment and branches[2].count == 1,"r16_branch_consequences")
		game.investigations.street_choice = -1
		ready("before_night")
		for i: int in 3: game.investigations.place_time(i,i)
		game.investigations.choose_relation(0,0); game.investigations.choose_relation(1,1); game.investigations.verify_time()
		for i: int in 3: game.investigations.reveal_time(i,3)
		panel.show_page(); await settle(); layout("r16_drag_ready")
		var touch := InputEventScreenTouch.new(); touch.pressed = true; touch.position = panel.attachment_receipt.get_global_rect().get_center(); panel._input(touch)
		var motion := InputEventScreenDrag.new()
		# The preview lane now sits above the papers; sample actual free space
		# below all candidates while the preview remains in that separate lane.
		motion.position = Vector2(panel.attachment_lane.get_global_rect().get_center().x,maxf(panel.attachment_receipt.get_global_rect().end.y,panel.attachment_target.get_global_rect().end.y)+2)
		panel._input(motion)
		check(panel.attachment_hover == "dragging" and panel.attachment_lane.get_global_rect().encloses(panel.drag_ghost.get_global_rect()) and not panel.attachment_target.get_global_rect().has_point(motion.position) and not panel.attachment_receipt.get_global_rect().has_point(motion.position),"r16_free_drag_state")
		motion.position = panel.attachment_target.get_global_rect().get_center(); panel._input(motion); check(panel.attachment_hover == "correct" and panel.drag_ghost.text.contains("放下後核對"),"r16_correct_target_state")
		motion.position = panel.attachment_receipt.get_global_rect().get_center(); panel._input(motion); check(panel.attachment_hover == "wrong" and panel.drag_ghost.text.contains("放下後核對"),"r16_wrong_target_state")
		touch.pressed = false; panel._input(touch); await settle(); check(not game.investigations.entry().complete,"r16_wrong_drop_does_not_complete")
		drag_attachment(); await settle(); persisted("r16_receipt")
		ready("three_voices"); game.investigations.begin_pin_review(); game.investigations.reference_support(0); game.investigations.reference_support(2)
		for i: int in 3: game.investigations.choose_pin(i,[0,2,0][i]); game.investigations.pin_record(i)
		game.investigations.unpin_record(0)
		check(game.investigations.entry().pins == [1,2] and game.investigations.entry().pin_choices == {"1":2,"2":0},"r16_local_repair_keeps_other_claims_and_lines")
		game.investigations.choose_pin(0,1); game.investigations.pin_record(0); game.investigations.seal_records(); persisted("r16_voices")
		panel.open_archive([0,1]); await settle(); layout("r16_archive_entry")
		check(panel.diagnostics().archive_indices == [0,1],"r16_archive_original_count")
		panel.open_original(0); await settle(); layout("r16_archive_original")
		check(panel.page == "original" and panel.original_return == "archive","r16_actual_original_reopened")
		press_text("回到封存證據鏈"); await settle(); check(panel.page == "chain" and panel.archive_focus == 0,"r16_return_to_referenced_chain")
	panel.close(); game.queue_free(); await settle()
	print("CONTENT_R16_CHECKS=%d FAILURES=%d" % [checks,failures]); quit(0 if failures == 0 else 1)
