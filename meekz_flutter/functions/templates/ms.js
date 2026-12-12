'use strict';

/**
 * Bahasa Melayu fallback templates. Same keys as en.js.
 * Wording is non-diagnostic and must always pass safety/safetyFilter.js.
 * Translations should be reviewed by a fluent speaker before UAT.
 */
module.exports = Object.freeze({
  language: 'ms',
  explanation: Object.freeze({
    low: 'Aktiviti yang selesai menunjukkan petunjuk berkaitan pembelajaran yang rendah dalam domain yang dinilai.',
    moderate:
      'Aktiviti yang selesai menunjukkan petunjuk berkaitan pembelajaran yang sederhana dalam domain yang dinilai.',
    high: 'Aktiviti yang selesai menunjukkan petunjuk berkaitan pembelajaran yang tinggi dalam domain yang dinilai.',
    inconclusive:
      'Keputusan saringan awal ini belum muktamad kerana maklumat aktiviti belum mencukupi untuk ringkasan penuh.',
    caution:
      'Keputusan saringan awal ini perlu dibaca dengan berhati-hati kerana corak semasa tugasan mungkin mempengaruhi kebolehpercayaan.',
  }),
  recommendation: Object.freeze({
    low: 'Teruskan aktiviti pembelajaran harian dan pantau perkembangan dari semasa ke semasa.',
    moderate:
      'Bincangkan petunjuk ini dengan ibu bapa, guru, kaunselor sekolah, atau kakitangan sokongan pendidikan.',
    high: 'Pertimbangkan pemerhatian lanjut dan panduan daripada profesional yang berkelayakan jika kebimbangan berterusan.',
    inconclusive:
      'Lengkapkan atau ulang semua domain sebelum menggunakan ringkasan ini untuk perbincangan lanjut.',
    caution:
      'Pertimbangkan untuk mengulang aktiviti apabila kanak-kanak sudah bersedia dan arahan difahami dengan jelas.',
  }),
  disclaimer:
    'Keputusan ini hanyalah petunjuk saringan awal. Ia bukan diagnosis dan tidak boleh menggantikan penilaian profesional oleh pakar perubatan, psikologi, atau pendidikan yang berkelayakan.',
});
