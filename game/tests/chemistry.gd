extends "res://tests/mission.gd"

const Notebook = preload("res://scripts/notebook.gd")
const SAVE := "user://test-chemistry.cfg"

func exercise() -> void:
	await wait_steps(8)
	var p = game.prep
	var a = p.analysis
	var lc = a.lc
	var s = a.sample
	s.calibration.fill(true)
	var b = p.batch
	b.tube = 10
	b.tube_ng = b.expected()*10
	b.weighed = 10
	b.recorded = true
	b.received = true
	b.loaded.assign(b.FRUIT_G)
	s.add("is")
	for i in 10: s.add("solvent")
	s.add("salt")
	s.vortex(3,true)
	s.spin(4)
	s.tip = true
	s.aspirate(b,1,false)
	s.dispense()
	s.vial_closed = true
	var clean: Dictionary = lc.acquire(s,b,true)
	verify(clean.accepted and is_equal_approx(s.vial_ml,0.995),"Clean injection and volume")
	s.vial_closed = false
	s.clear_vial()
	s.aspirate(b,1,false)
	s.dispense()
	s.vial_closed = true
	var dirty: Dictionary = lc.acquire(s,b,true)
	verify(s.dirty and dirty.area<clean.area and dirty.value<clean.value,"Reuse alters both area and ratio")
	verify(lc.memory>0 and lc.fouling>0,"Instrument carryover")
	lc.rinse()
	verify(lc.memory==0,"Rinse circuit")
	s.clear_vial()
	s.aspirate(b,1,true)
	var before: float = s.tip_dirt
	s.purify(1)
	verify(s.cleanup_ml==1 and s.tip_ml==0,"Isolate aliquot")
	s.process(2,false,10)
	verify(Notebook.save(game,SAVE)==OK and Notebook.restore(game,SAVE)==OK,"Save cleanup")
	s = a.sample
	s.process(4,false,10)
	s.eject()
	s.tip = true
	s.purify(1)
	verify(is_equal_approx(s.tip_dirt,0.12*before) and s.tip_ml==1,"Purification removes matrix")
	s.vial_closed = false
	s.dispense()
	s.vial_closed = true
	game.options.open_journal()
	lc.open()
	lc.fields.q1.value = 300
	lc.apply()
	game.options.close()
	s.result = lc.acquire(s,p.batch,true)
	verify(s.result.area==0 and not s.result.measurable,"Wrong transition")
	game.options.open_journal()
	lc.export_trace()
	verify("Export" in game.options.entries.text,"CSV exported")
	game.options.close()
	lc.method = lc.DEFAULTS.duplicate()
	lc.method.repeats = 3
	var initial: float = s.vial_ml
	var series: Dictionary = lc.sequence(s,p.batch,true)
	verify(series.runs.size()==3 and is_equal_approx(s.vial_ml,initial-0.015),"Three injections consume three aliquots")
	verify(series.runs[1].rt>=series.runs[0].rt,"Column load tracks injections")
	s.result = series
	lc.method.q1 = 300
	game.options.open_journal()
	game.options.save_results("user://test-results.zip")
	var zip := ZIPReader.new()
	verify(zip.open("user://test-results.zip")==OK,"Open results ZIP")
	if not failures:
		verify(zip.get_files().size()==5 and "V01.cod.xlsx" in zip.get_files(),"One workbook for three injections")
		var batch = JSON.parse_string(zip.read_file("batch_infos.json").get_string_from_utf8())
		var analyses = batch.batch_infos.analyses_infos
		verify(analyses.size()==3 and analyses.v01_003.weight==10 and analyses.v01_003.dilution_factor==1,"Recorded weighing")
		for i in 3:
			var name := "v01_%03d" % (i+1)
			var doc = JSON.parse_string(zip.read_file(name+".mzML.json").get_string_from_utf8())
			var event = doc.measures[0]
			verify(doc.analysis_infos.name==name and event.channels["1"].q1==256.1,"Acquired method "+name)
			verify(event.time.size()==3600 and event.time[1]==0.0025 and doc.measures[1].channels["1"].seg_id==2,"Time axis and ISTD")
		zip.close()
	game.options.close()
	var warm = a.Assay.new()
	var chilled = a.Assay.new()
	for i in 100:
		warm.process(1,false,10)
		chilled.process(1,true,10)
	verify(chilled.degraded<warm.degraded and chilled.temperature<4,"Cooling slows degradation")
	quit(1 if failures else 0)
