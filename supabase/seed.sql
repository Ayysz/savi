-- Data inventaris contoh untuk supabase start atau dijalankan sekali di SQL Editor.
insert into public.barang (id,nama,kategori,deskripsi,stok_total,kondisi,lokasi_simpan) values
('f343de55-d036-44b1-9377-c119ab8fb601','Proyektor Epson','elektronik','Proyektor presentasi dengan kabel HDMI dan tas.',2,'baik','Sekretariat, lemari A'),
('f343de55-d036-44b1-9377-c119ab8fb602','Handy talky','elektronik','Radio komunikasi panitia beserta pengisi daya.',8,'baik','Sekretariat, lemari B'),
('f343de55-d036-44b1-9377-c119ab8fb603','Tiang banner','perlengkapan_acara','Penyangga banner untuk kegiatan kampus.',4,'baik','Gudang acara'),
('f343de55-d036-44b1-9377-c119ab8fb604','Bola basket','olahraga','Bola latihan ukuran tujuh.',3,'baik','Rak olahraga')
on conflict (id) do nothing;
