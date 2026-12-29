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
};
