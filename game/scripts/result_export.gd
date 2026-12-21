extends RefCounted

# Same event/channel numbering as web/backend/app/services/exports.
const Assay = preload("res://scripts/assay.gd")
const SHEET_NS := "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
const REL_NS := "http://schemas.openxmlformats.org/officeDocument/2006/relationships"

static func events(method: Dictionary) -> Array:
	var polarity := "positive" if method.polarity>0 else "negative"
	# Only the quantifier is editable. The two other traces use fixed educational channels.
	return [
		{"name":"Marqueur fictif","rt":186.0,"channels":[
			[method.q1,method.q3,0,polarity,method.energy],
			[256.1,175.1,1,polarity,25.0]]},
		{"name":"ISTD","rt":369.0,"channels":[[342.2,168.1,2,"positive",35.0]]}
	]

static func injection(name: String, layout: Array, rows: Array) -> Dictionary:
	var times := []
	var signals := [[],[],[]]
	for row in rows:
		times.append(snappedf(row[0]/60.0,0.000001))
		for i in 3: signals[i].append(snappedf(row[i+1],0.000001))
	var measures := []
	for event in layout:
		var channels := {}
		for ch in event.channels:
			var ampl: Array = signals[ch[2]]
			channels[str(channels.size()+1)] = {
				"ampl":ampl,"ampl_min":ampl.min(),"ampl_max":ampl.max(),
				"segment":ch[2],"seg_id":ch[2],"ce":ch[4],"q1":ch[0],"q3":ch[1],
				"polarity":ch[3],"q1_res":null,"q3_res":null,"ev":null,"time_seg":null}
		measures.append({"event":measures.size()+1,"main_channel":1,"time":times,
			"time_step":rows[1][0]/60.0,"channels":channels})
	return {"analysis_infos":{"name":name},"measures":measures}

static func method_rows(layout: Array) -> Array:
	var header := [null,"event","name","num_cas","formula","loq","loq_unit","nb_peaks",
		"type","istd","istd_name","is_istd","group","ret_time","min_time","max_time","main_channel"]
	for n in [1,2]:
		for key in ["q1","q3","seg_id","polarity","q1_res","q3_res","ev"]:
			header.append("Ch.(%d) %s" % [n,key])
	for i in Assay.STANDARDS.size(): header.append("Conc.(%d)" % i)
	var rows := [header]
	for i in layout.size():
		var event: Dictionary = layout[i]
		var rt: float = event.rt/60.0
		var standard := i==1
		var row := [i,i+1,event.name,null,null,null,null,null,2 if standard else 3,
			2,layout[1].name,standard,null,rt,rt-0.1,rt+0.1,1]
		for ch in event.channels:
			row.append_array(ch.slice(0,4))
			row.append_array([null,null,null])
		row.resize(31)
		for level in Assay.STANDARDS: row.append(100.0 if standard else level)
		rows.append(row)
	return rows

# Minimal OOXML workbook with inline strings and explicit cell addresses for blank columns.
static func sheet(rows: Array) -> String:
	var xml := '<worksheet xmlns="%s"><sheetData>' % SHEET_NS
	for i in rows.size():
		xml += '<row r="%d">' % (i+1)
		for j in rows[i].size():
			var value = rows[i][j]
			if value==null: continue
			var column := ("" if j<26 else "A")+String.chr(65+j%26)
			var address := column+str(i+1)
			if value is String:
				xml += '<c r="%s" t="inlineStr"><is><t>%s</t></is></c>' % [address,value.xml_escape()]
			elif value is bool:
				xml += '<c r="%s" t="b"><v>%d</v></c>' % [address,int(value)]
			else:
				xml += '<c r="%s"><v>%s</v></c>' % [address,value]
		xml += '</row>'
	return xml+'</sheetData></worksheet>'

static func relationship(kind: String, target: String) -> String:
	return '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="%s/%s" Target="%s"/></Relationships>' % [REL_NS,kind,target]

static func workbook(layout: Array) -> PackedByteArray:
	return pack({
		"[Content_Types].xml":'<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
			<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
			<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
			<Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
			</Types>',
		"_rels/.rels":relationship("officeDocument","xl/workbook.xml"),
		"xl/workbook.xml":'<workbook xmlns="%s" xmlns:r="%s"><sheets><sheet name="molecules" sheetId="1" r:id="rId1"/></sheets></workbook>' % [SHEET_NS,REL_NS],
		"xl/_rels/workbook.xml.rels":relationship("worksheet","worksheets/sheet1.xml"),
		"xl/worksheets/sheet1.xml":sheet(method_rows(layout))
	})

static func pack(files: Dictionary) -> PackedByteArray:
	var temp := FileAccess.create_temp(FileAccess.WRITE,"betalab","zip",true)
	if not temp: return []
	var path := temp.get_path_absolute()
	temp.close()
	var zip := ZIPPacker.new()
	var ok := zip.open(path)==OK
	if ok:
		for name in files:
			var data = files[name]
			if data is String: data = data.to_utf8_buffer()
			if zip.start_file(name)!=OK or zip.write_file(data)!=OK or zip.close_file()!=OK:
				ok = false
				break
		ok = zip.close()==OK and ok
	var bytes := FileAccess.get_file_as_bytes(path) if ok else PackedByteArray()
	DirAccess.remove_absolute(path)
	return bytes

static func bundle(result: Dictionary, trace: Callable) -> PackedByteArray:
	if not result.has("method"): return []
	var layout := events(result.method)
	var book := workbook(layout)
	if book.is_empty(): return []
	var files := {"V01.cod.xlsx":book}
	var analyses := {}
	var runs: Array = result.get("runs",[result])
	for i in runs.size():
		var run: Dictionary = runs[i]
		var name := "v01_%03d" % (i+1)
		if run.has("weight"):
			analyses[name] = {"name":name,"weight":run.weight,
				"dilution_factor":run.extract_ml/10.0,"final_factor":1.0}
		files[name+".mzML.json"] = JSON.stringify(injection(name,layout,trace.call(run)))
	files["batch_infos.json"] = JSON.stringify({"batch_infos":{"analyses_infos":analyses}})
	return pack(files)
