extends RefCounted
# Small private SQLite database. Fixed schema and one leaf per saved revision.
# Header is page 1 of CREATE TABLE maps(payload text not null), page_size=32768.
const HEADER="eJztyrFOAkEQgOFdYugoie2WUtNSCOY6GpSWYglnYnJwRNdEK3w2n8y7UJBQ0dh9X+YvZjIvq+VbqdNr+77PJU3DT4gxPKYUzgbhInbdXe03GfXPp9/QDQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD8k1kc3o/HcVPytqn3+fjRN3h6rubrKq3ni2WV+svDMX83bd6lUn+VdGi7Pptm8gezUhyQ"
const PAGE=32768
const DB="user://maps.sqlite"

static func varint(n:int):
	var a=PackedByteArray([n&127])
	n>>=7
	while n:
		a.insert(0,(n&127)|128)
		n>>=7
	return a

static func write(rows,path=DB):
	if not rows or rows.size()>2048: return false
	var f=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return false
	f.big_endian=true
	f.store_buffer(Marshalls.base64_to_raw(HEADER).decompress(PAGE,FileAccess.COMPRESSION_DEFLATE))
	f.seek(28)
	f.store_32(rows.size()+(1 if rows.size()==1 else 2))
	f.seek(PAGE)
	var page=PackedByteArray()
	page.resize(PAGE)
	f.store_buffer(page)
	f.seek(PAGE)
	f.store_8(5)
	f.store_16(0)
	f.store_16(rows.size()-1)
	var pos=PAGE*2
	for i in range(1,rows.size()):
		var key=varint(i)
		pos-=4+key.size()
		f.seek(pos)
		f.store_32(i+2)
		f.store_buffer(key)
		f.seek(PAGE+10+i*2)
		f.store_16(pos-PAGE)
	f.seek(PAGE+5)
	f.store_16(pos-PAGE)
	f.store_8(0)
	f.store_32(rows.size()+(1 if rows.size()==1 else 2))
	for i in rows.size():
		var raw=JSON.stringify(rows[i]).to_utf8_buffer()
		if raw.size()>30000: return false
		var typ=varint(raw.size()*2+13)
		var payload=PackedByteArray([typ.size()+1])+typ+raw
		var cell=varint(payload.size())+varint(i+1)+payload
		var offset=PAGE-cell.size()
		f.seek(PAGE*((1 if rows.size()==1 else 2)+i))
		f.store_8(13)
		f.store_16(0)
		f.store_16(1)
		f.store_16(offset)
		f.store_8(0)
		f.store_16(offset)
		f.store_buffer(page.slice(0,offset-10))
		f.store_buffer(cell)
	f.flush()
	if f.get_error()!=OK: return false
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK

static func read(path=DB):
	var rows=[]
	if not FileAccess.file_exists(path): return rows
	var f=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>PAGE*2050: return rows
	f.big_endian=true
	for i in range(1 if f.get_length()==2*PAGE else 2,f.get_length()/PAGE):
		f.seek(i*PAGE+5)
		var a=f.get_16()
		if a<10 or a>PAGE-6: return []
		f.seek(i*PAGE+a)
		for j in 2:
			while f.get_8()>=128: pass
		var h=f.get_8()
		if h<2 or h>4: return []
		f.seek(f.get_position()+h-1)
		var row=JSON.parse_string(f.get_buffer((i+1)*PAGE-f.get_position()).get_string_from_utf8())
		if row is Dictionary: rows.append(row)
	return rows
