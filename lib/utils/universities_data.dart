/// ملف موحد يحتوي على قوائم الجامعات والتخصصات مع دعم اللغة
class UniversitiesData {
  // قائمة الجامعات والتخصصات (العربية)
  static const Map<String, List<String>> _universityMajorsAr = {
    'بوليتكنك فلسطين': [
      'هندسة الحاسوب',
      'هندسة البرمجيات',
      'هندسة الشبكات',
      'هندسة الكهرباء',
      'هندسة الإلكترونيات',
      'هندسة الميكاترونكس',
      'هندسة الاتصالات',
      'علوم الحاسوب',
      'نظم المعلومات',
      'غير ذلك',
    ],
    'القدس (أبو ديس)': [
      'علوم الحاسوب',
      'هندسة البرمجيات',
      'نظم المعلومات',
      'هندسة الحاسوب',
      'هندسة الشبكات',
      'الذكاء الاصطناعي',
      'الأمن السيبراني',
      'هندسة البيانات',
      'هندسة الويب',
      'غير ذلك',
    ],
    'القدس المفتوحة': [
      'تقنية المعلومات',
      'علوم الحاسوب',
      'نظم المعلومات',
      'هندسة البرمجيات',
      'الأمن السيبراني',
      'إدارة أعمال',
      'المحاسبة',
      'الاقتصاد',
      'التربية',
      'غير ذلك',
    ],
    'النجاح الوطنية': [
      'هندسة الحاسوب',
      'علوم الحاسوب',
      'هندسة البرمجيات',
      'هندسة الشبكات',
      'هندسة الاتصالات',
      'الذكاء الاصطناعي',
      'الأمن السيبراني',
      'هندسة البيانات',
      'نظم المعلومات',
      'غير ذلك',
    ],
    'بيرزيت': [
      'علوم الحاسوب',
      'هندسة الحاسوب',
      'هندسة البرمجيات',
      'نظم المعلومات',
      'الرياضيات',
      'الفيزياء',
      'الكيمياء',
      'الأحياء',
      'العلوم الطبية',
      'غير ذلك',
    ],
    'خضوري': [
      'هندسة الحاسوب',
      'هندسة البرمجيات',
      'هندسة الشبكات',
      'هندسة الاتصالات',
      'هندسة الكهرباء',
      'هندسة الإلكترونيات',
      'علوم الحاسوب',
      'نظم المعلومات',
      'الذكاء الاصطناعي',
      'غير ذلك',
    ],
    'الجامعة الأمريكية': [
      'Computer Science',
      'Software Engineering',
      'Computer Engineering',
      'Information Systems',
      'Data Science',
      'Cybersecurity',
      'Artificial Intelligence',
      'Web Development',
      'Mobile Development',
      'غير ذلك',
    ],
    'الزيتونة': [
      'هندسة الحاسوب',
      'هندسة البرمجيات',
      'علوم الحاسوب',
      'نظم المعلومات',
      'هندسة الشبكات',
      'الأمن السيبراني',
      'الذكاء الاصطناعي',
      'هندسة البيانات',
      'هندسة الويب',
      'غير ذلك',
    ],
  };

  // قائمة الجامعات والتخصصات (الإنجليزية)
  static const Map<String, List<String>> _universityMajorsEn = {
    'Palestine Polytechnic University': [
      'Computer Engineering',
      'Software Engineering',
      'Network Engineering',
      'Electrical Engineering',
      'Electronics Engineering',
      'Mechatronics Engineering',
      'Communications Engineering',
      'Computer Science',
      'Information Systems',
      'Other',
    ],
    'Al-Quds University (Abu Dis)': [
      'Computer Science',
      'Software Engineering',
      'Information Systems',
      'Computer Engineering',
      'Network Engineering',
      'Artificial Intelligence',
      'Cybersecurity',
      'Data Engineering',
      'Web Engineering',
      'Other',
    ],
    'Al-Quds Open University': [
      'Information Technology',
      'Computer Science',
      'Information Systems',
      'Software Engineering',
      'Cybersecurity',
      'Business Administration',
      'Accounting',
      'Economics',
      'Education',
      'Other',
    ],
    'An-Najah National University': [
      'Computer Engineering',
      'Computer Science',
      'Software Engineering',
      'Network Engineering',
      'Communications Engineering',
      'Artificial Intelligence',
      'Cybersecurity',
      'Data Engineering',
      'Information Systems',
      'Other',
    ],
    'Birzeit University': [
      'Computer Science',
      'Computer Engineering',
      'Software Engineering',
      'Information Systems',
      'Mathematics',
      'Physics',
      'Chemistry',
      'Biology',
      'Medical Sciences',
      'Other',
    ],
    'Khadoori University': [
      'Computer Engineering',
      'Software Engineering',
      'Network Engineering',
      'Communications Engineering',
      'Electrical Engineering',
      'Electronics Engineering',
      'Computer Science',
      'Information Systems',
      'Artificial Intelligence',
      'Other',
    ],
    'American University': [
      'Computer Science',
      'Software Engineering',
      'Computer Engineering',
      'Information Systems',
      'Data Science',
      'Cybersecurity',
      'Artificial Intelligence',
      'Web Development',
      'Mobile Development',
      'Other',
    ],
    'Al-Zaitouna University': [
      'Computer Engineering',
      'Software Engineering',
      'Computer Science',
      'Information Systems',
      'Network Engineering',
      'Cybersecurity',
      'Artificial Intelligence',
      'Data Engineering',
      'Web Engineering',
      'Other',
    ],
  };

  // خريطة لتحويل الاسم العربي إلى إنجليزي والعكس
  static const Map<String, String> _universityMapping = {
    // Arabic to English
    'بوليتكنك فلسطين': 'Palestine Polytechnic University',
    'القدس (أبو ديس)': 'Al-Quds University (Abu Dis)',
    'القدس المفتوحة': 'Al-Quds Open University',
    'النجاح الوطنية': 'An-Najah National University',
    'بيرزيت': 'Birzeit University',
    'خضوري': 'Khadoori University',
    'الجامعة الأمريكية': 'American University',
    'الزيتونة': 'Al-Zaitouna University',
    // English to Arabic
    'Palestine Polytechnic University': 'بوليتكنك فلسطين',
    'Al-Quds University (Abu Dis)': 'القدس (أبو ديس)',
    'Al-Quds Open University': 'القدس المفتوحة',
    'An-Najah National University': 'النجاح الوطنية',
    'Birzeit University': 'بيرزيت',
    'Khadoori University': 'خضوري',
    'American University': 'الجامعة الأمريكية',
    'Al-Zaitouna University': 'الزيتونة',
  };

  // قائمة المدن (العربية)
  static const List<String> _westBankCitiesAr = [
    'رام الله',
    'البيرة',
    'بيت لحم',
    'الخليل',
    'نابلس',
    'جنين',
    'طولكرم',
    'قلقيلية',
    'سلفيت',
    'أريحا',
    'طوباس',
    'بيت جالا',
    'بيت ساحور',
    'القدس',
    'بيت حنينا',
    'شعفاط',
    'العيزرية',
    'أبو ديس',
    'الزعيم',
    'جبلية',
    'دير دبوان',
    'دير غسانة',
    'عزون',
    'قباطية',
    'كفر قاسم',
    'مخيم بلاطة',
    'مخيم الجلزون',
    'مخيم شعفاط',
    'مخيم عايدة',
    'مخيم الدهيشة',
    'مخيم الفوار',
    'مخيم الفارعة',
    'مخيم نور شمس',
    'مخيم طولكرم',
    'مخيم جنين',
    'مخيم قلنديا',
    'مخيم العروب',
    'مخيم عين السلطان',
    'مخيم عقبة جبر',
  ];

  // قائمة المدن (الإنجليزية)
  static const List<String> _westBankCitiesEn = [
    'Ramallah',
    'Al-Bireh',
    'Bethlehem',
    'Hebron',
    'Nablus',
    'Jenin',
    'Tulkarm',
    'Qalqilya',
    'Salfit',
    'Jericho',
    'Tubas',
    'Beit Jala',
    'Beit Sahour',
    'Jerusalem',
    'Beit Hanina',
    'Shuafat',
    'Al-Eizariya',
    'Abu Dis',
    'Al-Zaeem',
    'Jabaliya',
    'Deir Dibwan',
    'Deir Ghassana',
    'Izzon',
    'Qabatiya',
    'Kafr Qassem',
    'Balata Camp',
    'Jalzoun Camp',
    'Shuafat Camp',
    'Aida Camp',
    'Deheishe Camp',
    'Al-Fawwar Camp',
    'Al-Farara Camp',
    'Nur Shams Camp',
    'Tulkarm Camp',
    'Jenin Camp',
    'Qalandiya Camp',
    'Al-Arub Camp',
    'Ain Sultan Camp',
    'Aqaba Jaber Camp',
  ];

  // خريطة لتحويل المدينة العربية إلى إنجليزية والعكس
  static const Map<String, String> _cityMapping = {
    // Arabic to English
    'رام الله': 'Ramallah',
    'البيرة': 'Al-Bireh',
    'بيت لحم': 'Bethlehem',
    'الخليل': 'Hebron',
    'نابلس': 'Nablus',
    'جنين': 'Jenin',
    'طولكرم': 'Tulkarm',
    'قلقيلية': 'Qalqilya',
    'سلفيت': 'Salfit',
    'أريحا': 'Jericho',
    'طوباس': 'Tubas',
    'بيت جالا': 'Beit Jala',
    'بيت ساحور': 'Beit Sahour',
    'القدس': 'Jerusalem',
    'بيت حنينا': 'Beit Hanina',
    'شعفاط': 'Shuafat',
    'العيزرية': 'Al-Eizariya',
    'أبو ديس': 'Abu Dis',
    'الزعيم': 'Al-Zaeem',
    'جبلية': 'Jabaliya',
    'دير دبوان': 'Deir Dibwan',
    'دير غسانة': 'Deir Ghassana',
    'عزون': 'Izzon',
    'قباطية': 'Qabatiya',
    'كفر قاسم': 'Kafr Qassem',
    'مخيم بلاطة': 'Balata Camp',
    'مخيم الجلزون': 'Jalzoun Camp',
    'مخيم شعفاط': 'Shuafat Camp',
    'مخيم عايدة': 'Aida Camp',
    'مخيم الدهيشة': 'Deheishe Camp',
    'مخيم الفوار': 'Al-Fawwar Camp',
    'مخيم الفارعة': 'Al-Farara Camp',
    'مخيم نور شمس': 'Nur Shams Camp',
    'مخيم طولكرم': 'Tulkarm Camp',
    'مخيم جنين': 'Jenin Camp',
    'مخيم قلنديا': 'Qalandiya Camp',
    'مخيم العروب': 'Al-Arub Camp',
    'مخيم عين السلطان': 'Ain Sultan Camp',
    'مخيم عقبة جبر': 'Aqaba Jaber Camp',
    // English to Arabic
    'Ramallah': 'رام الله',
    'Al-Bireh': 'البيرة',
    'Bethlehem': 'بيت لحم',
    'Hebron': 'الخليل',
    'Nablus': 'نابلس',
    'Jenin': 'جنين',
    'Tulkarm': 'طولكرم',
    'Qalqilya': 'قلقيلية',
    'Salfit': 'سلفيت',
    'Jericho': 'أريحا',
    'Tubas': 'طوباس',
    'Beit Jala': 'بيت جالا',
    'Beit Sahour': 'بيت ساحور',
    'Jerusalem': 'القدس',
    'Beit Hanina': 'بيت حنينا',
    'Shuafat': 'شعفاط',
    'Al-Eizariya': 'العيزرية',
    'Abu Dis': 'أبو ديس',
    'Al-Zaeem': 'الزعيم',
    'Jabaliya': 'جبلية',
    'Deir Dibwan': 'دير دبوان',
    'Deir Ghassana': 'دير غسانة',
    'Izzon': 'عزون',
    'Qabatiya': 'قباطية',
    'Kafr Qassem': 'كفر قاسم',
    'Balata Camp': 'مخيم بلاطة',
    'Jalzoun Camp': 'مخيم الجلزون',
    'Shuafat Camp': 'مخيم شعفاط',
    'Aida Camp': 'مخيم عايدة',
    'Deheishe Camp': 'مخيم الدهيشة',
    'Al-Fawwar Camp': 'مخيم الفوار',
    'Al-Farara Camp': 'مخيم الفارعة',
    'Nur Shams Camp': 'مخيم نور شمس',
    'Tulkarm Camp': 'مخيم طولكرم',
    'Jenin Camp': 'مخيم جنين',
    'Qalandiya Camp': 'مخيم قلنديا',
    'Al-Arub Camp': 'مخيم العروب',
    'Ain Sultan Camp': 'مخيم عين السلطان',
    'Aqaba Jaber Camp': 'مخيم عقبة جبر',
  };

  // خريطة تحويل التخصصات
  static const Map<String, String> _majorMapping = {
    // Arabic to English
    'هندسة الحاسوب': 'Computer Engineering',
    'هندسة البرمجيات': 'Software Engineering',
    'هندسة الشبكات': 'Network Engineering',
    'هندسة الكهرباء': 'Electrical Engineering',
    'هندسة الإلكترونيات': 'Electronics Engineering',
    'هندسة الميكاترونكس': 'Mechatronics Engineering',
    'هندسة الاتصالات': 'Communications Engineering',
    'علوم الحاسوب': 'Computer Science',
    'نظم المعلومات': 'Information Systems',
    'تقنية المعلومات': 'Information Technology',
    'الذكاء الاصطناعي': 'Artificial Intelligence',
    'الأمن السيبراني': 'Cybersecurity',
    'هندسة البيانات': 'Data Engineering',
    'هندسة الويب': 'Web Engineering',
    'الرياضيات': 'Mathematics',
    'الفيزياء': 'Physics',
    'الكيمياء': 'Chemistry',
    'الأحياء': 'Biology',
    'العلوم الطبية': 'Medical Sciences',
    'إدارة أعمال': 'Business Administration',
    'المحاسبة': 'Accounting',
    'الاقتصاد': 'Economics',
    'التربية': 'Education',
    'غير ذلك': 'Other',
    // English to Arabic (reverse)
    'Computer Engineering': 'هندسة الحاسوب',
    'Software Engineering': 'هندسة البرمجيات',
    'Network Engineering': 'هندسة الشبكات',
    'Electrical Engineering': 'هندسة الكهرباء',
    'Electronics Engineering': 'هندسة الإلكترونيات',
    'Mechatronics Engineering': 'هندسة الميكاترونكس',
    'Communications Engineering': 'هندسة الاتصالات',
    'Computer Science': 'علوم الحاسوب',
    'Information Systems': 'نظم المعلومات',
    'Information Technology': 'تقنية المعلومات',
    'Artificial Intelligence': 'الذكاء الاصطناعي',
    'Cybersecurity': 'الأمن السيبراني',
    'Data Engineering': 'هندسة البيانات',
    'Web Engineering': 'هندسة الويب',
    'Data Science': 'علوم البيانات',
    'Mobile Development': 'تطوير التطبيقات',
    'Web Development': 'تطوير الويب',
    'Mathematics': 'الرياضيات',
    'Physics': 'الفيزياء',
    'Chemistry': 'الكيمياء',
    'Biology': 'الأحياء',
    'Medical Sciences': 'العلوم الطبية',
    'Business Administration': 'إدارة أعمال',
    'Accounting': 'المحاسبة',
    'Economics': 'الاقتصاد',
    'Education': 'التربية',
    'Other': 'غير ذلك',
  };

  // الحصول على قائمة الجامعات حسب اللغة
  static List<String> getUniversities(String language) {
    if (language == 'en') {
      return _universityMajorsEn.keys.toList();
    }
    return _universityMajorsAr.keys.toList();
  }

  // الحصول على تخصصات جامعة معينة حسب اللغة
  static List<String> getMajorsForUniversity(String university, String language) {
    // university دائماً عربية (من قاعدة البيانات)
    // نحتاج إلى إيجاد التخصصات بالعربية أولاً ثم ترجمتها حسب اللغة
    
    // البحث في القائمة العربية أولاً (لأن البيانات محفوظة بالعربية)
    List<String> majorsAr = _universityMajorsAr[university] ?? ['غير ذلك'];
    
    if (language == 'en') {
      // ترجمة التخصصات للإنجليزية
      return majorsAr.map((major) => translateMajor(major, 'en') ?? major).toList();
    } else {
      // اللغة عربية - نستخدم مباشرة
      return majorsAr;
    }
  }

  // تحويل اسم الجامعة من لغة لأخرى
  static String? translateUniversity(String university, String toLanguage) {
    if (toLanguage == 'en') {
      return _universityMapping[university] ?? university;
    } else {
      // البحث عن المفتاح الذي يحتوي على القيمة
      for (var entry in _universityMapping.entries) {
        if (entry.value == university) {
          return entry.key;
        }
      }
      return university;
    }
  }

  // تحويل اسم المدينة من لغة لأخرى
  static String? translateCity(String city, String toLanguage) {
    if (toLanguage == 'en') {
      return _cityMapping[city] ?? city;
    } else {
      // البحث عن المفتاح الذي يحتوي على القيمة
      for (var entry in _cityMapping.entries) {
        if (entry.value == city) {
          return entry.key;
        }
      }
      return city;
    }
  }

  // تحويل اسم التخصص من لغة لأخرى
  static String? translateMajor(String major, String toLanguage) {
    if (toLanguage == 'en') {
      return _majorMapping[major] ?? major;
    } else {
      // البحث عن المفتاح الذي يحتوي على القيمة
      for (var entry in _majorMapping.entries) {
        if (entry.value == major) {
          return entry.key;
        }
      }
      return major;
    }
  }

  // الحصول على قائمة المدن حسب اللغة
  static List<String> getCities(String language) {
    if (language == 'en') {
      return _westBankCitiesEn;
    }
    return _westBankCitiesAr;
  }

  // دالة للحصول على الاسم المحلي (للحفظ في قاعدة البيانات - نستخدم العربية دائماً)
  static String getLocalizedUniversityName(String university, String language) {
    // للحفظ في قاعدة البيانات، نستخدم الاسم العربي دائماً
    // لكن للعرض نستخدم اللغة المختارة
    if (language == 'ar') {
      return university;
    }
    // إذا كان الاسم إنجليزي، نحوله للعربي للحفظ
    String? arabicName = translateUniversity(university, 'ar');
    return arabicName ?? university;
  }

  // دالة للحصول على الاسم المحلي للمدينة
  static String getLocalizedCityName(String city, String language) {
    if (language == 'ar') {
      return city;
    }
    String? arabicName = translateCity(city, 'ar');
    return arabicName ?? city;
  }

  // دالة للحصول على الاسم المحلي للتخصص
  static String getLocalizedMajorName(String major, String language) {
    if (language == 'ar') {
      return major;
    }
    String? arabicName = translateMajor(major, 'ar');
    return arabicName ?? major;
  }

  // للحفاظ على التوافق مع الكود القديم
  @Deprecated('Use getUniversities(language) instead')
  static List<String> get availableUniversities => _universityMajorsAr.keys.toList();


  @Deprecated('Use getCities(language) instead')
  static const List<String> westBankCities = _westBankCitiesAr;

  @Deprecated('Use getUniversities(language) instead')
  static const Map<String, List<String>> universityMajors = _universityMajorsAr;
}
