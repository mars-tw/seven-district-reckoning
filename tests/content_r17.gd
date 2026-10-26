extends "content_r16.gd"
## R17: independent tape, real wrong destination, local repair and archive loop.
func run() -> void:
	Engine.set_meta("seven_district_no_records",true)
	game = Main.new(); root.add_child(game)
	while not game.expansion_complete: await process_frame
	game.is_test_mode = true; game._new_game(); game.set_process(false); game.player.set_physics_process(false)
	var panel: CanvasLayer = game.investigation_panel
	for viewport: Vector2i in [Vector2i(390,844),Vector2i(320,568),Vector2i(844,390),Vector2i(1024,768)]:
		var completed_records := {}
		root.size = viewport; root.content_scale_size = viewport
		ready("second_help"); game.investigations.cite(0,2); game.investigations.cite(1,2); game.investigations.compare_choice(0)
		panel.show_page(); await settle(); layout("r17_consistent_review")
		var labels := JSON.stringify(panel.diagnostics().labels)
		check(not labels.contains("矛盾已確認") and labels.contains("尚欠甲件、乙件回看"),"r17_single_pending_review_state")
		panel.reviewed_originals = [0,1]; game.investigations.choose_action(0); persisted("r17_fee")
		completed_records.second_help = game.investigations.entry().duplicate(true)
		ready("before_night")
		for i: int in 3: game.investigations.place_time(i,i)
		game.investigations.choose_relation(0,0); game.investigations.choose_relation(1,1); game.investigations.verify_time()
		panel.show_page(); await settle()
		var mask: Control = panel.surface.find_child("VisibleTimeMask",true,false)
		mask.set_step(0,3); await settle()
		check(game.investigations.entry().reveal_steps == [3,0,0],"r17_only_a_reveals")
		mask.set_step(0,1); await settle(); check(game.investigations.entry().reveal_steps == [1,0,0],"r17_reverse_does_not_move_other_tapes")
		mask.set_step(0,3); mask.set_step(1,3); mask.set_step(2,3); await settle(); layout("r17_all_open")
		if viewport.y >= 400: check(panel.surface.find_child("OpenedTimeSeals",true,false) != null,"r17_torn_seals_remain_visible")
		if viewport.y >= 400:
			check(panel.diagnostics().buttons.any(func(b: Dictionary) -> bool: return b.text == "貼回收據" and not b.disabled and b.primary),"r17_reveal_enables_primary_attachment_action")
			press_text("貼回收據"); await settle()
			check(panel.selected_document == 0,"r17_primary_attachment_action_picks_up_receipt")
		check(is_instance_valid(panel.attachment_wrong) and panel.attachment_wrong != panel.attachment_receipt,"r17_distinct_wrong_destination")
		var touch := InputEventScreenTouch.new(); touch.pressed = true; touch.position = panel.attachment_receipt.get_global_rect().get_center(); panel._input(touch)
		var motion := InputEventScreenDrag.new(); motion.position = panel.attachment_wrong.get_global_rect().get_center(); panel._input(motion)
		check(panel.attachment_wrong.get_global_rect().has_point(motion.position) and panel.attachment_hover == "wrong" and panel.attachment_lane.get_global_rect().encloses(panel.drag_ghost.get_global_rect()) and not panel.attachment_wrong.get_global_rect().intersects(panel.drag_ghost.get_global_rect()),"r17_pointer_hits_wrong_and_preview_clears_all_destination_ink")
		touch.pressed = false; touch.position = motion.position; panel._input(touch)
		check(panel.attachment_returning and not game.investigations.entry().complete,"r17_wrong_drop_animates_without_completing")
		var emulated_click: Button = panel.attachment_receipt.find_children("*","Button",true,false)[0]
		emulated_click.pressed.emit()
		check(panel.attachment_returning and is_instance_valid(panel.drag_ghost),"r17_emulated_mouse_release_cannot_cancel_return")
		var release_position: Vector2 = panel.drag_ghost.position
		await create_timer(.2).timeout
		check(panel.attachment_returning and panel.drag_ghost.position != release_position,"r17_return_remains_visible_and_moves_over_wall_time")
		await create_timer(1.1).timeout; await settle()
		check(not panel.attachment_returning and panel.notice == "位置不對，收據已退回原位。","r17_return_finishes")
		drag_attachment(); await settle(); persisted("r17_receipt")
		completed_records.before_night = game.investigations.entry().duplicate(true)
		ready("three_voices"); game.investigations.begin_pin_review(); game.investigations.reference_support(0); game.investigations.reference_support(2)
		for i: int in 3: game.investigations.choose_pin(i,[0,2,0][i]); game.investigations.pin_record(i)
		panel.page = "pinning"; panel.show_page(); await settle(); layout("r17_wrong_pin")
		press_text("拔釘 17：50"); await settle(); layout("r17_only_one_unpinned")
		check(panel.page == "pinning" and game.investigations.entry().pins == [1,2],"r17_intermediate_ribbon_visible")
		check(panel.surface.find_child("PinnedClaim0",true,false) == null and panel.surface.find_child("PinnedClaim1",true,false) != null and panel.surface.find_child("PinnedClaim2",true,false) != null,"r17_exact_two_claims_remain")
		check(panel.diagnostics().buttons.any(func(b: Dictionary) -> bool: return b.text == "封存三筆判定" and b.disabled),"r17_unpinned_cannot_seal")
		press_text("判定 17：50"); await settle(); press_text("反駁陳奕廷：\n全在後"); press_text("釘上 17：50"); await settle(); layout("r17_repaired")
		game.investigations.seal_records(); persisted("r17_voices")
		completed_records.three_voices = game.investigations.entry().duplicate(true)
		game.investigations.records = completed_records
		for id: String in ["second_help","before_night","three_voices"]:
			game.investigations.active = id
			check(game.investigations.entry().complete,"r17_revisit_completed_"+id)
			panel.close(); game.player.global_position = game.investigations.result_position()
			var field: Node3D = game.get_node("InvestigationField"); field._process(0); await settle()
			check(field.result_diagnostics().objects == (3 if id == "before_night" else 2),"r17_actual_world_original_count_"+id)
			if viewport.y >= 480:
				check(field.near_reading.is_visible_in_tree() and root.get_visible_rect().encloses(field.near_reading.get_global_rect()),"r17_close_reading_in_view_"+id)
			if id == "second_help":
				game.investigations.street_choice = 2; field._process(0); field.revisit_archive(); await settle()
				check(panel.archive_indices == [1] and field.result_diagnostics().objects == 1,"r17_single_retained_document_only")
				check(panel.diagnostics().buttons.filter(func(b: Dictionary) -> bool: return b.text.begins_with("回看原件｜")).size() == 1,"r17_single_original_entry")
				game.investigations.street_choice = -1
			panel.open_archive([0,1,2] if id == "before_night" else [0,1]); await settle(); layout("r17_archive_"+id)
			panel.open_original(0); await settle(); layout("r17_original_"+id)
			check(panel.diagnostics().labels.any(func(l: Dictionary) -> bool: return l.text.begins_with("提供者：")),"r17_provider_visible_"+id)
			press_text("回到封存證據鏈"); await settle(); layout("r17_chain_"+id)
			check(panel.page == "chain" and panel.archive_focus == 0,"r17_archive_chain_focus_"+id)
	panel.close(); game.queue_free(); await settle()
	print("CONTENT_R17_CHECKS=%d FAILURES=%d" % [checks,failures]); quit(0 if failures == 0 else 1)
