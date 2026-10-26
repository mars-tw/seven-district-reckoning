extends "content_r16.gd"
## R17: independent tape, real wrong destination, local repair and archive loop.
func layout(context: String) -> void:
	super.layout(context)
	var ui: Dictionary = game.investigation_panel.diagnostics()
	for ink: Dictionary in ui.labels+ui.buttons:
		for line: String in ink.rendered_text.split("\n"):
			var orphan := RegEx.new(); orphan.compile("^[\\p{Han}]{1,4}｜$")
			check(not orphan.search(line),"r20_all_pages_no_separator_orphan_"+context+ink.text)
	for ink: Dictionary in ui.labels:
		for control: Dictionary in ui.buttons:
			check(not Rect2(ink.rect[0],ink.rect[1],ink.rect[2],ink.rect[3]).intersects(Rect2(control.rect[0],control.rect[1],control.rect[2],control.rect[3])),"r20_label_button_clear_"+str(root.size)+context+"_"+ink.text+" / "+control.text)

func exact_quotes() -> void:
	var original := JSON.stringify(game.investigations.definition("three_voices").documents)
	var quotes := RegEx.new(); quotes.compile("[「『]([^」』]+)[」』]")
	for source: String in ["res://scripts/content/content_investigations.gd","res://scripts/ui/investigation_panel.gd"]:
		var code := FileAccess.get_file_as_string(source)
		for bad: String in ["『全部』","『全在後』","『全在前』","『前後都有』"]: check(not code.contains(bad),"r20_no_paraphrase_as_quote_"+bad)
	for ink: Dictionary in game.investigation_panel.diagnostics().labels:
		for match_value: RegExMatch in quotes.search_all(ink.text): check(original.contains(match_value.get_string(1)),"r20_quote_verbatim_"+match_value.get_string(1))

func candidate_styles() -> void:
	var panel: CanvasLayer = game.investigation_panel
	var b: Button = panel.attachment_wrong.find_children("*","Button",true,false)[0]
	var c: Button = panel.attachment_target.find_children("*","Button",true,false)[0]
	check(b.get_meta("original_text").get_slice("\n",1) == c.get_meta("original_text").get_slice("\n",1),"r20_same_candidate_prompt")
	for state: String in ["normal","hover","pressed","focus"]:
		var left: StyleBoxFlat = b.get_theme_stylebox(state); var right: StyleBoxFlat = c.get_theme_stylebox(state)
		check(left.bg_color == right.bg_color and left.border_color == right.border_color and left.get_border_width_min() == right.get_border_width_min(),"r20_same_candidate_"+state)
	var left: StyleBoxFlat = panel.surface.find_child("AttachmentCandidateB",true,false).get_theme_stylebox("panel")
	var right: StyleBoxFlat = panel.surface.find_child("AttachmentTarget",true,false).get_theme_stylebox("panel")
	check(left.border_color == right.border_color and left.border_color != Color("ffb800"),"r20_equal_neutral_frames")

func run() -> void:
	Engine.set_meta("seven_district_no_records",true)
	game = Main.new(); root.add_child(game)
	while not game.expansion_complete: await process_frame
	game.is_test_mode = true; game._new_game(); game.set_process(false); game.player.set_physics_process(false)
	var panel: CanvasLayer = game.investigation_panel
	for viewport: Vector2i in [Vector2i(390,844),Vector2i(320,568),Vector2i(568,320),Vector2i(844,390),Vector2i(1024,768)]:
		var completed_records := {}
		root.size = viewport; root.content_scale_size = viewport
		ready("second_help"); game.investigations.cite(0,2); game.investigations.cite(1,2); game.investigations.compare_choice(0)
		panel.show_page(); await settle(); layout("r20_consistent_review")
		check(panel.surface.find_children("ActionConsequence*","Label",true,false).size() == 3,"r20_three_short_consequences")
		for b: Dictionary in panel.diagnostics().buttons:
			for line: String in b.rendered_text.split("\n"): check(not line in ["原件","甲｜","乙｜","丙｜"],"r20_no_short_orphan")
			if b.text.contains("受理"): check(b.rendered_text.contains("受理"),"r20_no_split_shouli")
		var labels := JSON.stringify(panel.diagnostics().labels)
		check(not labels.contains("矛盾已確認") and labels.contains("尚欠甲件、乙件回看"),"r20_single_pending_review_state")
		panel.reviewed_originals = [0,1]; game.investigations.choose_action(0); persisted("r20_fee")
		completed_records.second_help = game.investigations.entry().duplicate(true)
		game.investigations.street_choice = 1; panel.payment_reviewed.clear()
		panel.open_archive([0,1]); await settle(); panel.open_original(0); await settle(); layout("r20_payment_first_original")
		check(panel.payment_reviewed == [0],"r20_payment_one_source_is_partial")
		press_text("回店核對另一份"); await settle(); panel.open_original(1); await settle()
		press_text("回到封存證據鏈"); await settle(); layout("r20_payment_followup_complete")
		check(panel.payment_reviewed == [0,1] and game.investigations.entry() == completed_records.second_help,"r20_payment_followup_preserves_formal_record")
		check(JSON.stringify(panel.diagnostics().labels).contains("撤回結果未知"),"r20_payment_no_recovery_claim")
		game.investigations.street_choice = -1
		ready("before_night")
		check(game.investigations.definition().documents[0].text.contains("本張先完成，才交給摘要引用。"),"r20_a_quote_matches_original")
		check(game.investigations.definition().documents[1].text.contains("已收到前張收據，晚班尚未開始。"),"r20_b_quote_matches_original")
		for i: int in 3: game.investigations.place_time(i,i)
		game.investigations.choose_relation(0,0); game.investigations.choose_relation(1,1); game.investigations.verify_time()
		panel.show_page(); await settle()
		var mask: Control = panel.surface.find_child("VisibleTimeMask",true,false)
		mask.set_step(0,3); await settle()
		check(game.investigations.entry().reveal_steps == [3,0,0],"r20_only_a_reveals")
		mask.set_step(0,1); await settle(); check(game.investigations.entry().reveal_steps == [1,0,0],"r20_reverse_does_not_move_other_tapes")
		mask.set_step(0,2); await settle(); check(game.investigations.entry().reveal_steps == [2,0,0],"r20_exact_second_detent")
		mask.set_step(0,3); mask.set_step(1,3); mask.set_step(2,3); await settle(); layout("r20_all_open")
		if viewport.y >= 400: check(panel.surface.find_child("OpenedTimeSeals",true,false) != null,"r20_torn_seals_remain_visible")
		if viewport.y >= 400:
			check(panel.diagnostics().buttons.any(func(b: Dictionary) -> bool: return b.text == "貼回收據" and not b.disabled and b.primary),"r20_reveal_enables_primary_attachment_action")
			press_text("貼回收據"); await settle()
			check(panel.selected_document == 0,"r20_primary_attachment_action_picks_up_receipt")
		candidate_styles()
		for paper: Control in [panel.attachment_receipt,panel.attachment_wrong,panel.attachment_target]:
			var heading: Label = paper.get_child(0).get_child(0)
			check(not heading.text.contains("｜"),"r20_no_separator_in_source_heading")
		check(not JSON.stringify(panel.diagnostics()).contains("請把甲收據拖進丙"),"r20_no_answer_in_instruction")
		check(str(panel.attachment_target.get_child(0).get_child(0).get_meta("original_text")).contains("原件附件袋") and str(panel.attachment_wrong.get_child(0).get_child(0).get_meta("original_text")).contains("影本引用欄"),"r20_distinct_destination_roles")
		check(is_instance_valid(panel.attachment_wrong) and panel.attachment_wrong != panel.attachment_receipt,"r20_distinct_wrong_destination")
		var touch := InputEventScreenTouch.new(); touch.pressed = true; touch.position = panel.attachment_receipt.get_global_rect().get_center(); panel._input(touch)
		var motion := InputEventScreenDrag.new(); motion.position = panel.attachment_wrong.get_global_rect().get_center(); panel._input(motion)
		check(panel.attachment_wrong.get_global_rect().has_point(motion.position) and panel.attachment_hover == "wrong" and panel.attachment_lane.get_global_rect().encloses(panel.drag_ghost.get_global_rect()) and not panel.attachment_wrong.get_global_rect().intersects(panel.drag_ghost.get_global_rect()),"r20_pointer_hits_wrong_and_preview_clears_all_destination_ink")
		for candidate: Control in [panel.attachment_wrong,panel.attachment_target]:
			var bounds := candidate.get_global_rect()
			for point: Vector2 in [bounds.position+Vector2(5,5),bounds.get_center(),bounds.end-Vector2(5,5)]:
				motion.position = point; panel._input(motion)
				check(panel.attachment_lane.get_global_rect().encloses(panel.drag_ghost.get_global_rect()),"r20_top_center_bottom_preview_stays_in_safe_lane")
				for ink: Dictionary in panel.diagnostics().labels+panel.diagnostics().buttons:
					check(not panel.drag_ghost.get_global_rect().intersects(Rect2(ink.rect[0],ink.rect[1],ink.rect[2],ink.rect[3])),"r20_preview_never_covers_ink_"+ink.text)
		motion.position = panel.attachment_wrong.get_global_rect().get_center(); panel._input(motion)
		var neutral_text: String = panel.drag_ghost.text
		var neutral_ink: Color = panel.drag_ghost.get_theme_color("font_color")
		var neutral_border: Color = panel.drag_ghost.get_theme_stylebox("normal").border_color
		motion.position = panel.attachment_target.get_global_rect().get_center(); panel._input(motion)
		check(panel.drag_ghost.text == neutral_text and panel.drag_ghost.get_theme_color("font_color") == neutral_ink and panel.drag_ghost.get_theme_stylebox("normal").border_color == neutral_border,"r20_hover_cannot_reveal_correctness")
		check(neutral_ink == Color("16181d") and not game.investigations.entry().complete,"r20_hover_uses_neutral_ink_without_completing")
		motion.position = panel.attachment_wrong.get_global_rect().get_center(); panel._input(motion)
		touch.pressed = false; touch.position = motion.position; panel._input(touch)
		check(panel.attachment_returning and not game.investigations.entry().complete,"r20_wrong_drop_animates_without_completing")
		var emulated_click: Button = panel.attachment_receipt.find_children("*","Button",true,false)[0]
		emulated_click.pressed.emit()
		check(panel.attachment_returning and is_instance_valid(panel.drag_ghost),"r20_emulated_mouse_release_cannot_cancel_return")
		var release_position: Vector2 = panel.drag_ghost.position
		await create_timer(.2).timeout
		check(panel.attachment_lane.get_global_rect().encloses(panel.drag_ghost.get_global_rect()),"r20_return_preview_in_safe_lane")
		check(panel.attachment_returning and panel.drag_ghost.position != release_position,"r20_return_remains_visible_and_moves_over_wall_time")
		await create_timer(1.1).timeout; await settle()
		check(not panel.attachment_returning and panel.notice == "位置不對，收據已退回原位。","r20_return_finishes")
		drag_attachment(); await settle(); persisted("r20_receipt")
		completed_records.before_night = game.investigations.entry().duplicate(true)
		panel.show_page(); await settle(); layout("r20_sealed_no_overlap")
		check(panel.surface.find_child("TapedReceipt",true,false).size.y == 34,"r20_static_attachment_link_only")
		var sealed_layout: Array = panel.diagnostics().labels.duplicate(true)
		panel.page = "chain"; panel.show_page(); await settle()
		panel.page = "evidence"; panel.show_page(); await settle()
		check(panel.diagnostics().labels == sealed_layout,"r20_sealed_revisit_identical")
		check(not JSON.stringify(sealed_layout).contains("附件：甲"),"r20_sealed_no_misleading_b_label")
		ready("three_voices"); game.investigations.begin_pin_review(); game.investigations.reference_support(0); game.investigations.reference_support(2)
		for i: int in 3: game.investigations.choose_pin(i,[0,2,0][i]); game.investigations.pin_record(i)
		panel.page = "pinning"; panel.show_page(); await settle(); layout("r20_wrong_pin"); exact_quotes()
		check(panel._pin_feedback("他說的"+"『"+"全部"+"』") == "他說的全部","r20_old_save_quote_display_safe")
		check(not panel.surface.find_child("SourceContextFill",true,false).visible,"r20_no_squashed_art")
		check(panel.surface.find_child("WrongClaimContrast",true,false) != null,"r20_wrong_pin_quote_and_time_together")
		check(JSON.stringify(panel.diagnostics().labels).contains("不能封存"),"r20_explicit_seal_block")
		press_text("拔釘 17：50"); await settle(); layout("r20_only_one_unpinned")
		check(panel.page == "pinning" and game.investigations.entry().pins == [1,2],"r20_intermediate_ribbon_visible")
		check(panel.surface.find_child("PinnedClaim0",true,false) == null and panel.surface.find_child("PinnedClaim1",true,false) != null and panel.surface.find_child("PinnedClaim2",true,false) != null,"r20_exact_two_claims_remain")
		check(panel.diagnostics().buttons.any(func(b: Dictionary) -> bool: return b.text == "封存三筆判定" and b.disabled),"r20_unpinned_cannot_seal")
		press_text("判定 17：50"); await settle(); press_text("反駁陳奕廷：\n全在後"); press_text("釘上 17：50"); await settle(); layout("r20_repaired"); exact_quotes()
		check(not panel.surface.find_child("WrongClaimContrast",true,false).show_quote,"r20_resolved_summary_replaces_error")
		game.investigations.seal_records(); persisted("r20_voices")
		completed_records.three_voices = game.investigations.entry().duplicate(true)
		game.investigations.records = completed_records
		for id: String in ["second_help","before_night","three_voices"]:
			game.investigations.active = id
			check(game.investigations.entry().complete,"r20_revisit_completed_"+id)
			panel.close(); game.player.global_position = game.investigations.result_position()
			var field: Node3D = game.get_node("InvestigationField"); field._process(0); await settle()
			check(field.result_diagnostics().objects == (3 if id == "before_night" else 2),"r20_actual_world_original_count_"+id)
			if viewport.y >= 480:
				check(field.near_reading.is_visible_in_tree() and root.get_visible_rect().encloses(field.near_reading.get_global_rect()),"r20_close_reading_in_view_"+id)
			if id == "second_help":
				if viewport.y >= 480:
					var portrait: TextureRect = field.near_reading.find_child("MeiqingArchivePortrait",true,false)
					check(is_instance_valid(portrait) and portrait.size.x >= 64 and portrait.size.y >= 64,"r20_clear_64px_portrait")
					check(portrait.texture is AtlasTexture and portrait.texture.region.size.x >= 300,"r20_normal_resolution_head_source")
					check(field.archive_face.visible,"r20_close_world_face_uses_same_portrait")
				game.investigations.street_choice = 2; field._process(0); field.revisit_archive(); await settle()
				check(panel.archive_indices == [1] and field.result_diagnostics().objects == 1,"r20_single_retained_document_only")
				check(panel.diagnostics().buttons.filter(func(b: Dictionary) -> bool: return b.text.begins_with("回看原件｜")).size() == 1,"r20_single_original_entry")
				panel.page = "chain"; panel.archive_focus = 1; panel.show_page(); await settle()
				check(not panel.surface.find_child("SourceContextFill",true,false).visible and panel.illustration_caption() != "封存｜原件已歸位","r20_single_replay_consistent_text_and_photo")
				game.investigations.street_choice = -1
			panel.open_archive([0,1,2] if id == "before_night" else [0,1]); await settle(); layout("r20_archive_"+id)
			panel.open_original(0); await settle(); layout("r20_original_"+id)
			check(panel.diagnostics().labels.any(func(l: Dictionary) -> bool: return l.text.begins_with("提供者：")),"r20_provider_visible_"+id)
			press_text("回到封存證據鏈"); await settle(); layout("r20_chain_"+id)
			check(panel.page == "chain" and panel.archive_focus == 0,"r20_archive_chain_focus_"+id)
	panel.close(); game.queue_free(); await settle()
	print("CONTENT_R20_CHECKS=%d FAILURES=%d" % [checks,failures]); quit(0 if failures == 0 else 1)
