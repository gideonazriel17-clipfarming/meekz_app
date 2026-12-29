part of 'app_strings.dart';

// Bahasa Melayu. DRAFT: every text here needs a native Malay speaker's
// check before use with families (listed in STRINGS_FOR_REVIEW.md).
// Locked terms: rendah / sederhana / tinggi / belum muktamad; berkaitan
// literasi, berkaitan numerasi, tingkah laku tugasan berkaitan perhatian;
// Boleh dipercayai / Perlu disemak / Tidak lengkap; Gesaan panduan rujukan.
const Map<AppText, String> _ms = {
  // ── General ────────────────────────────────────────────────────────────
  AppText.back: 'Kembali',
  AppText.cancel: 'Batal',
  AppText.done: 'Selesai',
  AppText.tryAgain: 'Cuba lagi',
  AppText.loading: 'Memuatkan…',
  AppText.save: 'Simpan perubahan',
  AppText.signOut: 'Log keluar',
  AppText.yourName: 'Nama anda',
  AppText.nameNeeded: 'Sila masukkan nama anda.',
  AppText.iAmA: 'Saya seorang',
  AppText.emailAddress: 'Alamat e-mel',
  AppText.password: 'Kata laluan',

  // ── Adult roles ────────────────────────────────────────────────────────
  AppText.roleParent: 'Ibu bapa',
  AppText.roleTeacher: 'Guru',
  AppText.roleCounsellor: 'Kaunselor',
  AppText.roleSupport: 'Kakitangan sokongan',
  AppText.roleCounsellorLong: 'Kaunselor Sekolah',
  AppText.roleSupportLong: 'Kakitangan Sokongan',
  AppText.roleAdmin: 'Pentadbir',

  // ── Errors ─────────────────────────────────────────────────────────────
  AppText.errorOffline: 'Nampaknya tiada sambungan internet. Sila semak '
      'sambungan dan cuba lagi.',
  AppText.errorNoAccess:
      'Ini tidak dapat dibuka dengan akaun anda. Sila log masuk semula.',
  AppText.errorNotFound:
      'Item ini tidak dapat ditemui. Ia mungkin telah dipadam.',
  AppText.errorGeneral: 'Ada sesuatu yang tidak kena. Sila cuba lagi.',
  AppText.errorPageNotFound: 'Halaman ini tidak dapat ditemui.',
  AppText.errorWrongPassword: 'Kata laluan itu tidak betul. Sila cuba lagi.',
  AppText.errorTooManyAttempts: 'Terlalu banyak percubaan. Sila tunggu '
      'beberapa minit dan cuba lagi.',
  AppText.errorSignInAgain: 'Demi keselamatan anda, sila log keluar, log '
      'masuk semula, kemudian cuba sekali lagi.',
  AppText.errorInvalidEmail: 'Sila masukkan alamat e-mel yang sah.',
  AppText.errorBackHome: 'Kembali ke laman utama',

  // ── Interface language ─────────────────────────────────────────────────
  AppText.languageTitle: 'Bahasa aplikasi',
  AppText.languageHint: 'Bahasa untuk menu dan mesej aplikasi. Permainan '
      'dan laporan menggunakan bahasa pilihan setiap kanak-kanak.',

  // ── Onboarding ─────────────────────────────────────────────────────────
  AppText.onboardingWelcomeTitle: 'Selamat Datang\nke Meekz',
  AppText.onboardingWelcomeBody: 'Alat saringan berasaskan permainan yang '
      'membantu mengenal pasti petunjuk pembelajaran awal kanak-kanak '
      'berumur 6 hingga 8 tahun.',
  AppText.onboardingFunTitle: 'Seronok untuk kanak-kanak,\nBerguna untuk anda',
  AppText.onboardingFunBody: 'Permainan pendek yang merangkumi aspek '
      'berkaitan literasi, berkaitan numerasi dan tingkah laku tugasan '
      'berkaitan perhatian, selesai dalam beberapa minit sahaja.',
  AppText.onboardingIndicatorsTitle: 'Petunjuk pembelajaran awal',
  AppText.onboardingIndicatorsBody: 'Meekz menyediakan petunjuk awal untuk '
      'membimbing perbincangan dengan guru dan profesional yang berkelayakan.',
  AppText.onboardingNext: 'Seterusnya',
  AppText.onboardingGetStarted: 'Mula',
  AppText.onboardingSkip: 'Langkau',

  // ── Sign in / sign up ──────────────────────────────────────────────────
  AppText.authBackToWelcome: 'Kembali ke halaman alu-aluan',
  AppText.authTagline: 'Saringan petunjuk pembelajaran · Umur 6–8',
  AppText.authSignIn: 'Log Masuk',
  AppText.authSignUp: 'Daftar',
  AppText.authUnexpected: 'Ralat yang tidak dijangka berlaku. Sila cuba lagi.',
  AppText.authEmailInvalid: 'Masukkan e-mel yang sah',
  AppText.authPasswordShort: 'Sekurang-kurangnya 6 aksara',
  AppText.authFullName: 'Nama penuh',
  AppText.authNameRequired: 'Nama diperlukan',
  AppText.authConsentRequired:
      'Anda perlu menerima kenyataan persetujuan untuk meneruskan.',
  AppText.authCreateAccount: 'Cipta Akaun',
  AppText.authErrNotConfigured: 'Firebase Authentication belum disediakan '
      'untuk projek ini. Dayakan log masuk E-mel/Kata Laluan dalam Firebase '
      'Console.',
  AppText.authErrUserNotFound: 'Tiada akaun ditemui dengan e-mel ini.',
  AppText.authErrWrongPassword: 'Kata laluan salah. Sila cuba lagi.',
  AppText.authErrInvalidCredential: 'E-mel atau kata laluan salah.',
  AppText.authErrEmailInUse: 'Akaun dengan e-mel ini sudah wujud.',
  AppText.authErrWeakPassword:
      'Kata laluan terlalu lemah. Gunakan sekurang-kurangnya 6 aksara.',
  AppText.authErrNetwork: 'Tiada sambungan internet. Sila semak rangkaian anda.',
  AppText.authErrFailed: 'Pengesahan gagal. Sila cuba lagi.',

  // ── Forgot password ────────────────────────────────────────────────────
  AppText.forgotLink: 'Lupa kata laluan?',
  AppText.forgotTitle: 'Tetapkan semula kata laluan',
  AppText.forgotHint: 'Masukkan alamat e-mel yang anda gunakan semasa '
      'mendaftar. Kami akan menghantar pautan untuk memilih kata laluan '
      'baharu.',
  AppText.forgotSend: 'Hantar pautan',
  AppText.forgotSent: 'Jika akaun wujud untuk {email}, pautan untuk '
      'menetapkan semula kata laluan telah dihantar. Sila semak peti masuk '
      'dan folder spam.',

  // ── Consent ────────────────────────────────────────────────────────────
  AppText.consentStatement: 'Saya faham bahawa Meekz hanya menyediakan '
      'petunjuk saringan awal, dan saya bersetuju data disimpan dengan '
      'selamat untuk tujuan ini.',
  AppText.consentTitle: 'Lengkapkan persediaan',
  AppText.consentIntro: 'Sebelum menggunakan Meekz, sila tambah butiran anda '
      'dan baca kenyataan persetujuan.',
  AppText.consentMustTick:
      'Sila tandakan kenyataan persetujuan untuk meneruskan.',
  AppText.consentSave: 'Simpan dan teruskan',

  // ── Privacy and about ──────────────────────────────────────────────────
  AppText.privacyTitle: 'Privasi dan tentang Meekz',
  AppText.privacyWhatHeading: 'Apa itu Meekz',
  AppText.privacyWhatBody: 'Meekz ialah prototaip saringan untuk kanak-kanak '
      'berumur 6 hingga 8 tahun, dibina untuk projek tahun akhir universiti. '
      'Aktiviti pendek seperti permainan memberikan petunjuk awal berkaitan '
      'literasi, berkaitan numerasi dan tingkah laku tugasan berkaitan '
      'perhatian. Setiap petunjuk adalah rendah, sederhana, tinggi atau '
      'belum muktamad. Petunjuk ini datang daripada peraturan tetap dalam '
      'aplikasi, bukan daripada AI. Petunjuk sederhana atau tinggi ialah '
      'gesaan untuk pemerhatian lanjut oleh profesional yang berkelayakan.',
  AppText.privacyStoredHeading: 'Apa yang disimpan',
  AppText.privacyStoredBody: 'Nama, alamat e-mel, peranan dan pilihan '
      'persetujuan anda. Bagi setiap kanak-kanak: nama atau nama panggilan '
      'yang anda masukkan, umur, bahasa pilihan, serta jantina dan tahun '
      'persekolahan jika anda menambahnya. Bagi setiap saringan: jawapan dan '
      'masa tindak balas daripada aktiviti, petunjuk yang dikira daripadanya, '
      'dan penerangan bertulis.',
  AppText.privacyWhereHeading: 'Di mana ia disimpan',
  AppText.privacyWhereBody: 'Dalam Google Firebase (Cloud Firestore), '
      'dipautkan kepada akaun anda. Dalam aplikasi, hanya anda boleh melihat '
      'atau mengubahnya. Pembangun projek boleh mengakses pangkalan data '
      'untuk menyelenggaranya.',
  AppText.privacyExplanationHeading: 'Penerangan bertulis',
  AppText.privacyExplanationBody: 'Untuk menulis penerangan dalam bahasa '
      'mudah bagi setiap bidang, Meekz hanya menghantar tahap petunjuk, tahap '
      'kebolehpercayaan, kiraan daripada aktiviti (contohnya berapa banyak '
      'jawapan yang betul, dilangkau atau perlahan, dan berapa banyak bintang '
      'yang diketik) dan bahasa laporan, melalui pelayan Meekz sendiri, '
      'kepada perkhidmatan AI. Nama, umur dan sekolah kanak-kanak serta '
      'butiran anda tidak pernah dihantar. AI hanya menerangkan keputusan; ia '
      'tidak menentukannya. Jika AI tidak tersedia, laporan menunjukkan '
      '"Penerangan tidak tersedia" dan anda boleh cuba lagi; petunjuk dan '
      'gesaan panduan rujukan sentiasa ditunjukkan.',
  AppText.privacyKeptHeading: 'Berapa lama ia disimpan',
  AppText.privacyKeptBody: 'Sehingga anda memadamkannya. Profil kanak-kanak '
      'yang dipindahkan ke Tong Kitar Semula dipadam secara kekal {days} '
      'hari kemudian; Meekz melakukannya apabila anda membuka Tong Kitar '
      'Semula selepas itu.',
  AppText.privacyChoicesHeading: 'Pilihan anda',
  AppText.privacyChoicesBody: 'Anda boleh mengedit profil kanak-kanak, '
      'memindahkannya ke Tong Kitar Semula, atau memadamkannya secara kekal '
      'bersama semua keputusannya. Di skrin Akaun, anda boleh menarik balik '
      'persetujuan (saringan baharu kemudiannya dijeda), memadam semua data, '
      'atau memadam akaun anda bersama semua data.',

  // ── Account screen ────────────────────────────────────────────────────────
  AppText.accountTitle: 'Akaun',
  AppText.accountDetails: 'Butiran anda',
  AppText.accountSaved: 'Butiran anda telah disimpan.',
  AppText.accountPasswordHint: 'Kami akan menghantar e-mel berisi pautan untuk memilih kata laluan baharu.',
  AppText.accountSendReset: 'Hantar e-mel tetapan semula kata laluan',
  AppText.accountResetSent: 'Pautan untuk menetapkan semula kata laluan anda telah dihantar ke {email}. Sila semak peti masuk dan folder spam.',
  AppText.accountConsentTitle: 'Persetujuan',
  AppText.accountConsentGiven: 'Persetujuan diberikan',
  AppText.accountConsentWithdrawn: 'Persetujuan ditarik balik: saringan baharu dijeda',
  AppText.accountConsentSince: 'Kali terakhir diubah pada {date}.',
  AppText.accountWithdraw: 'Tarik balik persetujuan',
  AppText.accountWithdrawTitle: 'Tarik balik persetujuan?',
  AppText.accountWithdrawMessage: 'Saringan baharu akan disekat sehingga anda memberikan persetujuan semula. Keputusan yang telah disimpan kekal dalam Meekz sehingga anda memadamkannya. Anda juga boleh memadam semua data anda sekarang.',
  AppText.accountWithdrawOnly: 'Tarik balik sahaja',
  AppText.accountWithdrawAndDelete: 'Tarik balik dan padam semua data',
  AppText.accountWithdrawnSaved: 'Persetujuan ditarik balik. Saringan baharu dijeda.',
  AppText.accountDeleteAllTitle: 'Padam semua data sekarang?',
  AppText.accountDeleteAllMessage: 'Ini memadam setiap profil kanak-kanak, termasuk yang berada dalam Tong Kitar Semula, serta semua saringan, keputusan permainan dan laporan mereka. Akaun anda kekal, jadi anda boleh log masuk semula kemudian. Tindakan ini tidak boleh dibuat asal.',
  AppText.accountDeleteAllConfirm: 'Padam semua data',
  AppText.accountAllDeleted: 'Persetujuan ditarik balik dan semua data kanak-kanak dipadam secara kekal.',
  AppText.accountGiveConsent: 'Beri persetujuan semula',
  AppText.accountGiveConsentTitle: 'Beri persetujuan',
  AppText.accountAgreeBox: 'Saya telah membaca dan bersetuju dengan kenyataan ini.',
  AppText.accountGiveConsentConfirm: 'Beri persetujuan',
  AppText.accountConsentSaved: 'Terima kasih. Persetujuan telah direkodkan.',
  AppText.accountDeleteTitle: 'Padam akaun',
  AppText.accountDeleteHint: 'Memadam akaun anda, setiap profil kanak-kanak (termasuk Tong Kitar Semula) dan semua saringan serta laporan. Tindakan ini tidak boleh dibuat asal.',
  AppText.accountDeleteAccount: 'Padam akaun dan semua data',
  AppText.accountDeleteAccountTitle: 'Padam akaun anda?',
  AppText.accountDeleteAccountMessage: 'Semua yang anda simpan dalam Meekz akan dipadam secara kekal: akaun anda, semua profil kanak-kanak, dan semua saringan serta laporan. Untuk mengesahkan, sila masukkan kata laluan anda.',
  AppText.accountPasswordNeeded: 'Sila masukkan kata laluan anda.',
  AppText.accountDeleteAccountConfirm: 'Padam semuanya',
  AppText.accountAccountDeleted: 'Akaun anda dan semua data telah dipadam secara kekal.',

  // ── Shared labels (indicators, reliability, history, dates) ───────────────
  AppText.overallIndicator: 'Penunjuk keseluruhan',
  AppText.literacyIndicator: 'Penunjuk berkaitan literasi',
  AppText.numeracyIndicator: 'Penunjuk berkaitan numerasi',
  AppText.attentionIndicator: 'Penunjuk tingkah laku tugasan berkaitan perhatian',
  AppText.levelLow: 'rendah',
  AppText.levelModerate: 'sederhana',
  AppText.levelHigh: 'tinggi',
  AppText.levelInconclusive: 'belum muktamad',
  AppText.reliabilityValid: 'Boleh dipercayai',
  AppText.reliabilityCaution: 'Perlu disemak',
  AppText.reliabilityInvalid: 'Tidak lengkap',
  AppText.reliabilityInvalidBody: 'Tidak semua domain telah diselesaikan. Keputusan ini perlu diulang sebelum ditafsirkan.',
  AppText.reliabilityCautionBody: 'Sesetengah corak tugasan mungkin telah menjejaskan kebolehpercayaan. Pertimbangkan untuk mengulang aktiviti.',
  AppText.domainLiteracy: 'Berkaitan literasi',
  AppText.domainNumeracy: 'Berkaitan numerasi',
  AppText.domainAttention: 'Tingkah laku tugasan berkaitan perhatian',
  AppText.historyCompleted: 'Selesai',
  AppText.historyEndedEarly: 'Ditamatkan awal',
  AppText.historyUnfinished: 'Belum selesai',
  AppText.historyDiscarded: 'Dibuang',
  AppText.dateNotRecorded: 'Tarikh tidak direkodkan',
  AppText.referralGuidanceTitle: 'Gesaan panduan rujukan',
  AppText.childAge: 'Umur {age}',
  AppText.addChild: 'Tambah Kanak-kanak',

  // ── Home screen and Recycle Bin ───────────────────────────────────────────
  AppText.dashboardChildrenHint: 'Ketik nama kanak-kanak untuk melihat saringan mereka, atau "Mulakan Saringan" untuk bermula.',
  AppText.dashboardChildren: 'Kanak-kanak',
  AppText.dashboardRecycleBin: 'Tong Kitar Semula',
  AppText.dashboardLoadingProfiles: 'Memuatkan profil…',
  AppText.dashboardHello: 'Helo, {name} 👋',
  AppText.dashboardStartScreening: 'Mulakan Saringan',
  AppText.dashboardNoChildren: 'Belum ada kanak-kanak ditambah',
  AppText.dashboardNoChildrenHint: 'Ketik "Tambah Kanak-kanak" untuk membuat profil\ndan memulakan sesi saringan.',
  AppText.dashboardRestored: '{name} berjaya dipulihkan!',
  AppText.dashboardBinEmpty: 'Tong Kitar Semula kosong',
  AppText.dashboardRestore: 'Pulihkan',

  // ── Child screen ──────────────────────────────────────────────────────────
  AppText.childEdit: 'Sunting profil',
  AppText.childAgeAndLanguage: 'Umur {age}  ·  {language}',
  AppText.childLastScreened: 'Saringan terakhir: {date}.',
  AppText.childNotScreened: 'Belum disaring.',
  AppText.childStartNew: 'Mulakan saringan baharu',
  AppText.childCompare: 'Bandingkan dua saringan',
  AppText.childHistory: 'Sejarah saringan',
  AppText.childNoHistory: 'Belum ada saringan.',
  AppText.childActivities: '{done} daripada 3 aktiviti',

  // ── Compare screenings ────────────────────────────────────────────────────
  AppText.compareTitle: 'Bandingkan saringan',
  AppText.compareIntro: 'Pilih dua saringan yang telah selesai untuk melihat perbandingan setiap penunjuk.',
  AppText.compareFrom: 'Saringan lebih awal',
  AppText.compareTo: 'Saringan kemudian',
  AppText.compareEndedEarlyNote: '(ditamatkan awal)',
  AppText.compareNeedTwo: 'Dua saringan yang telah selesai diperlukan sebelum perbandingan boleh dibuat.',
  AppText.compareChooseDifferent: 'Pilih dua saringan yang berbeza.',
  AppText.compareFromTo: 'Dari {a} hingga {b}',
  AppText.compareCaution: 'Perubahan antara dua saringan boleh berlaku atas banyak sebab, seperti keadaan kanak-kanak pada hari itu. Penunjuk ini adalah awal dan sebaiknya dibaca bersama pemerhatian anda setiap hari.',
  AppText.compareGuidanceFrom: 'Berdasarkan saringan terkini yang telah selesai sahaja ({date}).',
  AppText.compareOpenLatestReport: 'Buka laporan terkini untuk melihat gesaan panduan rujukannya.',
  AppText.compareStayed: '{measure}: kekal {level}.',
  AppText.compareChanged: '{measure}: berubah daripada {from} kepada {to}.',
  AppText.compareReliability: 'Kebolehpercayaan pada {date}: {status}.',

  // ── Deleting a child profile ──────────────────────────────────────────────
  AppText.deletionMoreOptions: 'Lagi pilihan',
  AppText.deletionMoveToBin: 'Alih ke Tong Kitar Semula',
  AppText.deletionBinTitle: 'Alih ke Tong Kitar Semula?',
  AppText.deletionDeleteForever: 'Padam secara kekal',
  AppText.deletionForeverTitle: 'Padam {name} secara kekal?',
  AppText.deletionForeverMessage: 'Ini memadam profil {name} serta semua saringan, keputusan permainan dan laporannya daripada Meekz. Tindakan ini tidak boleh dibuat asal.',
  AppText.deletionDeleting: 'Sedang memadam…',
  AppText.deletionDeleted: '{name} telah dipadam secara kekal.',
  AppText.deletionUnfinished: 'Pemadaman belum selesai. Ia akan selesai apabila anda membuka Tong Kitar Semula, atau anda boleh cuba lagi di sana.',
  AppText.deletionGoesOn: 'Dipadam secara kekal selepas {date}',
  AppText.deletionPending: 'Pemadaman belum selesai',
  AppText.deletionFinishDeleting: 'Selesaikan pemadaman',
  AppText.deletionBinMessage: '{name} akan dialihkan ke Tong Kitar Semula bersama semua keputusan saringan. Anda boleh memulihkannya dari Tong Kitar Semula di skrin utama dalam tempoh {days} hari; selepas itu ia dipadam secara kekal.',
  AppText.deletionThisProfile: 'Profil ini',
  AppText.deletionBinExplainer: 'Profil di sini disembunyikan daripada skrin utama dan keputusannya disimpan. Setiap profil dipadam secara kekal {days} hari selepas dialihkan ke sini. Meekz melakukannya apabila anda membuka Tong Kitar Semula.',

  // ── Deletion errors ───────────────────────────────────────────────────────
  AppText.deletionChildNotFound: 'Profil kanak-kanak ini tidak dapat ditemui. Ia mungkin telah dipadam.',
  AppText.deletionCannotRestore: 'Profil ini sedang dipadam secara kekal dan tidak boleh dipulihkan.',

  // ── Starting a screening ──────────────────────────────────────────────────
  AppText.startStarting: 'Memulakan saringan…',
  AppText.startTitle: 'Sebelum anda bermula',
  AppText.startIntro: 'Sila sahkan perkara berikut sebelum {name} memulakan saringan ini:',
  AppText.startConfirm: 'Saya sahkan, mula',
  AppText.startOpenTitle: 'Saringan belum selesai',
  AppText.startDiscardNote: 'Jika anda membuangnya, aktiviti yang telah dimainkan di dalamnya tidak akan digunakan dalam mana-mana laporan.',
  AppText.startResume: 'Sambung',
  AppText.startDiscardAndNew: 'Buang dan mulakan baharu',
  AppText.startPoint1: 'Saya ibu bapa atau penjaga {name}, atau saya mendapat kebenaran mereka untuk saringan ini.',
  AppText.startPoint2: '{name} sudah bersedia untuk bermain sekarang, dan saya akan berada berdekatan.',
  AppText.startPoint3: 'Saya faham bahawa Meekz hanya memberikan penunjuk saringan awal, bukan penilaian profesional.',
  AppText.startOpenMessageOn: '{name} mempunyai saringan yang dimulakan pada {date} dan belum selesai ({done} daripada 3 aktiviti telah dibuat).',
  AppText.startOpenMessage: '{name} mempunyai saringan yang telah dimulakan dan belum selesai ({done} daripada 3 aktiviti telah dibuat).',

  // ── Consent withdrawn ─────────────────────────────────────────────────────
  AppText.consentGateTitle: 'Persetujuan diperlukan',
  AppText.consentGateMessage: 'Anda telah menarik balik persetujuan, jadi saringan baharu tidak boleh dimulakan atau diteruskan. Keputusan yang disimpan masih ada di sini. Untuk menyaring semula, berikan persetujuan di skrin Akaun.',
  AppText.consentGateClose: 'Tutup',
  AppText.consentGateReview: 'Pergi ke Akaun',
  AppText.consentGateNotice: 'Persetujuan ditarik balik: saringan baharu dijeda.',
  AppText.consentGateBlocked: 'Persetujuan telah ditarik balik, jadi aktiviti ini tidak boleh dimainkan. Anda boleh memberikan persetujuan semula di skrin Akaun.',

  // ── Slow connection ───────────────────────────────────────────────────────
  AppText.loadingSlow: 'Ini mengambil masa lebih lama daripada biasa. Sila semak sambungan internet.',
  AppText.loadingSlowSave: 'Masih menyimpan. Sila semak sambungan internet. Meekz akan selesai menyimpan dengan sendirinya apabila sambungan pulih, jadi tidak perlu bermula semula.',

  // ── Screening progress errors ─────────────────────────────────────────────
  AppText.progressAlreadyDone: 'Aktiviti ini sudah dibuat untuk saringan ini. Setiap aktiviti boleh dimainkan sekali bagi setiap saringan.',
  AppText.progressSessionFinished: 'Saringan ini sudah selesai. Mulakan saringan baharu untuk bermain semula.',
  AppText.progressSessionDiscarded: 'Saringan ini telah dibuang. Mulakan saringan baharu untuk bermain semula.',
  AppText.progressNothingToReport: 'Selesaikan sekurang-kurangnya satu aktiviti sebelum menamatkan saringan lebih awal.',

  // ── Child profile form ────────────────────────────────────────────────────
  AppText.childFormAgeNeeded: 'Sila pilih umur kanak-kanak.',
  AppText.childFormEditTitle: 'Sunting Profil Kanak-kanak',
  AppText.childFormLoading: 'Memuatkan profil…',
  AppText.childFormNameTitle: 'Nama atau nama panggilan kanak-kanak',
  AppText.childFormNameLabel: 'Nama / Nama panggilan',
  AppText.childFormNameHint: 'cth. Amir, Lily',
  AppText.childFormNameRequired: 'Nama diperlukan',
  AppText.childFormAge: 'Umur',
  AppText.childFormAgeHint: 'Meekz menyokong kanak-kanak berumur 6 hingga 8 tahun sahaja.',
  AppText.childFormYears: 'tahun',
  AppText.childFormGender: 'Jantina (pilihan)',
  AppText.childFormBoy: '👦 Lelaki',
  AppText.childFormGirl: '👧 Perempuan',
  AppText.childFormPreferNot: 'Tidak mahu menyatakan',
  AppText.childFormLanguage: 'Bahasa pilihan',
  AppText.childFormSchoolYear: 'Tahun persekolahan (pilihan)',
  AppText.childFormSchoolHint: 'cth. Tahun 1, Darjah 1',
  AppText.childFormSave: 'Simpan Perubahan',

  // ── Screening menu ────────────────────────────────────────────────────────
  AppText.assessmentDone: 'Selesai',
  AppText.assessmentSignedOut: 'Sila log masuk semula.',
  AppText.assessmentLeaveHint: 'Anda boleh keluar dan kembali kemudian. Aktiviti yang telah selesai disimpan.',
  AppText.assessmentDiscard: 'Buang',
  AppText.assessmentDiscardTitle: 'Buang saringan ini?',
  AppText.assessmentDiscardMessage: 'Aktiviti yang telah dimainkan dalam saringan ini tidak akan digunakan dalam mana-mana laporan, dan saringan ini tidak boleh diteruskan. Untuk menyimpannya bagi kemudian, kembali sahaja.',
  AppText.assessmentKeep: 'Simpan',
  AppText.assessmentDiscardConfirm: 'Buang',
  AppText.assessmentEndEarly: 'Tamatkan awal dan lihat laporan',
  AppText.assessmentEndEarlyTitle: 'Tamatkan saringan sekarang?',
  AppText.assessmentKeepPlaying: 'Teruskan bermain',
  AppText.assessmentEndEarlyConfirm: 'Tamatkan dan lihat laporan',
  AppText.assessmentClosedFinished: 'Saringan ini sudah selesai.',
  AppText.assessmentClosedDiscarded: 'Saringan ini telah dibuang. Mulakan saringan baharu dari skrin utama.',
  AppText.assessmentViewReport: 'Lihat laporan',
  AppText.assessmentEndEarlyMessageOne: '{done} daripada 3 aktiviti telah dibuat. Laporan akan menunjukkan aktiviti yang belum dibuat sebagai belum muktamad, dan saringan ini tidak boleh diteruskan selepas itu.',
  AppText.assessmentEndEarlyMessage: '{done} daripada 3 aktiviti telah dibuat. Laporan akan menunjukkan aktiviti yang belum dibuat sebagai belum muktamad, dan saringan ini tidak boleh diteruskan selepas itu.',
  AppText.assessmentLoading: 'Memuatkan sesi…',
  AppText.assessmentTitle: 'Penilaian',
  AppText.assessmentDomains: 'Domain Saringan',
  AppText.assessmentDomainsHint: 'Selesaikan ketiga-tiga aktiviti untuk menghasilkan laporan penuh.',
  AppText.assessmentViewFullReport: 'Lihat Laporan Penuh',
  AppText.assessmentRemaining: '{count} domain lagi',
  AppText.assessmentProgress: '{completed} daripada {total} domain selesai',
  AppText.assessmentLiteracyHint: 'Corak bacaan, kesedaran fonik dan pengecaman huruf.',
  AppText.assessmentNumeracyHint: 'Deria nombor, membilang dan aritmetik asas.',
  AppText.assessmentAttentionHint: 'Tumpuan berterusan, kawalan impuls dan ketekalan tugasan.',
  AppText.assessmentStart: 'Mula',

  // ── Games (child's language) ──────────────────────────────────────────────
  AppText.gameLoadFailed: 'Aktiviti ini tidak dapat dimuatkan. Sila kembali dan cuba lagi.',
  AppText.gameSizeTap: '{rounds} pusingan pendek · {practice} latihan + {turns} giliran',
  AppText.gameSizeGoNoGo: '{practice} latihan + {pictures} gambar · kira-kira 1 minit',
  AppText.gameSaving: 'Menyimpan keputusan…',
  AppText.gameSaveFailed: 'Keputusan tidak dapat disimpan. Sila semak sambungan internet dan cuba lagi.',
  AppText.gameExit: 'Keluar',
  AppText.gameExitTitle: 'Keluar daripada permainan?',
  AppText.gameExitMessage: 'Kemajuan untuk domain ini tidak akan disimpan.',
  AppText.gameContinue: 'Teruskan',
  AppText.gameStart: 'Mula',
  AppText.gameNext: 'Seterusnya',
  AppText.gameSkip: 'Langkau',
  AppText.gamePractice: 'Latihan',
  AppText.gameReady: 'Sedia untuk bermula?',
  AppText.gameStartActivity: 'Mulakan Aktiviti',
  AppText.gameInstructionsLiteracy: 'Anak anda akan bermain Penangkap Bunyi: dua pusingan pendek di mana mereka mendengar bunyi atau perkataan dan mengetik huruf atau gambar yang sepadan. Setiap pusingan bermula dengan giliran latihan. Bacakan setiap gesaan dalam belon kata dengan kuat, tepat seperti yang tertulis. Apabila perkataan muncul pada kad, jangan bacakan kad itu: anak anda yang membacanya. Jangan tunjuk atau beri petunjuk kepada jawapan.',
  AppText.gameInstructionsNumeracy: 'Anak anda akan bermain tiga permainan nombor yang pendek: mengetik bahagian yang lebih banyak, mengetik sejumlah objek dan kemudian tanda betul, dan mencari nombor. Setiap pusingan bermula dengan giliran latihan. Bacakan setiap gesaan dalam belon kata dengan kuat, tepat seperti yang tertulis. Jangan tunjuk, membilang bersama atau beri petunjuk kepada jawapan.',
  AppText.gameInstructionsAttention: 'Anak anda akan melihat bintang, bulan atau awan, satu demi satu. Mereka mengetik bintang sahaja, secepat yang boleh, dan tidak mengetik bulan atau awan. Terdapat 3 gambar latihan dahulu. Bacakan setiap arahan pada skrin dengan kuat, tepat seperti yang tertulis. Sila jangan membantu semasa permainan.',
  AppText.gameReadAloudBubble: 'Orang dewasa: bacakan belon kata dengan kuat, tepat seperti yang tertulis.',
  AppText.gameReadAloudText: 'Orang dewasa: bacakan ini dengan kuat, tepat seperti yang tertulis.',

  // ── Report (screening's language) ─────────────────────────────────────────
  // Same wording as the 24 Dec report text (ReportText), now in the table.
  AppText.reportGenerating: 'Menjana laporan…',
  AppText.reportTitle: 'Laporan Saringan',
  AppText.reportOverall: 'Keseluruhan',
  AppText.reportBannerLow: 'Penunjuk Rendah',
  AppText.reportBannerModerate: 'Penunjuk Sederhana',
  AppText.reportBannerHigh: 'Penunjuk Tinggi',
  AppText.reportBannerInconclusive: 'Belum muktamad',
  AppText.reportDomainIndicators: 'Penunjuk Domain',
  AppText.reportBasedOn: 'Berdasarkan aktiviti yang telah selesai',
  AppText.reportSuggestTitle: 'Apa yang ditunjukkan oleh keputusan',
  AppText.reportWriting: 'Menyediakan penerangan…',
  AppText.reportUnavailable: 'Penerangan tidak tersedia',
  AppText.reportUnavailableHint: 'Penerangan bertulis tidak dapat disediakan buat masa ini. Petunjuk, gesaan panduan rujukan dan penafian di halaman ini adalah lengkap.',
  AppText.reportGeneratedOn: 'Dijana pada {date}',
  AppText.reportBackToDashboard: 'Kembali ke Papan Pemuka',
  AppText.reportIncompleteTitle: 'Saringan tidak lengkap',
  AppText.reportIncompleteOne: 'Saringan ini ditamatkan awal: hanya {done} daripada 3 aktiviti telah diselesaikan. Aktiviti yang belum diselesaikan ditunjukkan sebagai belum muktamad, jadi laporan ini hanya memberikan gambaran separa.',
  AppText.reportIncomplete: 'Saringan ini ditamatkan awal: hanya {done} daripada 3 aktiviti telah diselesaikan. Aktiviti yang belum diselesaikan ditunjukkan sebagai belum muktamad, jadi laporan ini hanya memberikan gambaran separa.',

  // ── Error messages from the services ──────────────────────────────────────
  AppText.errorSomethingWrong: 'Ada sesuatu yang tidak kena',
  AppText.errorExplanationService: 'Perkhidmatan penerangan tidak tersedia.',
  AppText.errorSignInFirst: 'Sila log masuk dahulu.',
  AppText.errorChildNotFound: 'Profil kanak-kanak tidak ditemui.',
  AppText.errorChildDeletedNoUpdate: 'Profil kanak-kanak yang telah dipadam tidak boleh dikemas kini.',
  AppText.errorChildNotDeleted: 'Profil kanak-kanak ini tidak dipadam.',
  AppText.errorNegativeMetrics: 'Metrik keputusan permainan tidak boleh negatif.',
  AppText.errorExplanationNotSaved: 'Penerangan tidak dapat disimpan.',
  AppText.errorClassificationNotFound: 'Klasifikasi berasaskan peraturan tidak ditemui.',
  AppText.errorConsentMissing: 'Persetujuan mesti diberikan sebelum saringan.',
  AppText.errorAdultConsentRequired: 'Persetujuan orang dewasa diperlukan sebelum saringan.',
  AppText.errorSessionNotFound: 'Sesi saringan tidak ditemui.',
  AppText.errorAgeRange: 'Hanya kanak-kanak berumur 6 hingga 8 tahun boleh meneruskan saringan.',
  AppText.errorAnswerCounts: 'Jawapan betul dan salah tidak boleh melebihi jumlah soalan.',
  AppText.errorNotEligible: 'Profil kanak-kanak ini tidak layak untuk memulakan saringan.',
  AppText.errorFinishSetup: 'Sila lengkapkan tetapan akaun anda dan semak kenyataan persetujuan.',
};
