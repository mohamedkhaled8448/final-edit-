import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'locale_provider.dart';

class S {
  static S of(BuildContext context) => S._(Provider.of<LocaleProvider>(context, listen: false).isArabic);

  final bool _ar;
  S._(this._ar);

  String _t(String en, String ar) => _ar ? ar : en;

  // App
  String get appTitle => _t('City Library', 'مكتبة المدينة');

  // Auth
  String get welcomeBack => _t('Welcome Back', 'مرحبا بعودتك');
  String get email => _t('Email', 'البريد الإلكتروني');
  String get password => _t('Password', 'كلمة المرور');
  String get signIn => _t('Sign In', 'تسجيل الدخول');
  String get noAccount => _t("Don't have an account? Sign Up", 'ليس لديك حساب؟ سجل الآن');
  String get createAccount => _t('Create Account', 'إنشاء حساب');
  String get fullName => _t('Full Name', 'الاسم الكامل');
  String get confirmPassword => _t('Confirm Password', 'تأكيد كلمة المرور');
  String get haveAccount => _t('Already have an account? Sign In', 'لديك حساب بالفعل؟ تسجيل الدخول');
  String get enterEmail => _t('Please enter your email', 'الرجاء إدخال البريد الإلكتروني');
  String get validEmail => _t('Please enter a valid email', 'الرجاء إدخال بريد إلكتروني صحيح');
  String get enterPassword => _t('Please enter your password', 'الرجاء إدخال كلمة المرور');
  String get nameRequired => _t('Name is required', 'الاسم مطلوب');
  String get emailRequired => _t('Email is required', 'البريد الإلكتروني مطلوب');
  String get mtiEmailOnly => _t('Must use @mti.edu.eg email', 'يجب التسجيل باستخدام البريد الجامعي @mti.edu.eg فقط');
  String get passwordRequired => _t('Password is required', 'كلمة المرور مطلوبة');
  String get passwordMinLength => _t('Password must be at least 6 characters', 'كلمة المرور يجب أن تكون 6 حروف على الأقل');
  String get passwordsNoMatch => _t('Passwords do not match', 'كلمتا المرور غير متطابقتين');

  // Nav
  String get home => _t('Home', 'الرئيسية');
  String get search => _t('Search', 'البحث');
  String get myBooks => _t('My Books', 'كتبي');
  String get rooms => _t('Rooms', 'الغرف');
  String get profile => _t('Profile', 'الملف الشخصي');

  // Home
  String hello(String name) => _t('Hello, $name', 'مرحبا، $name');
  String get whatToRead => _t('What will you read today?', 'ماذا ستقرأ اليوم؟');
  String get refresh => _t('Refresh', 'تحديث');
  String get featured => _t('Featured', 'مميز');
  String get discoverBooks => _t('Discover Amazing Books', 'اكتشف كتبا مذهلة');
  String browseCollection(int count) => _t('Browse our collection of $count books across multiple genres', 'تصفح مجموعتنا من $count كتاب عبر أقسام متعددة');
  String get topRated => _t('Top Rated', 'الأعلى تقييما');
  String get popularNow => _t('Popular Now', 'شائع الآن');
  String get recommendedForYou => _t('Recommended for You', 'موصى به لك');
  String get recentAdditions => _t('Recent Additions', 'إضافات حديثة');
  String get noBooksAvailable => _t('No books available.', 'لا توجد كتب متاحة.');

  // Search
  String get searchBooks => _t('Search Books', 'البحث عن كتب');
  String get searchBooksAuthors => _t('Search books, authors...', 'ابحث عن كتب، مؤلفين...');
  String get category => _t('Category', 'القسم');
  String get filterByCategory => _t('Filter by Category', 'تصفية حسب القسم');
  String get all => _t('All', 'الكل');
  String results(int count) => _t('$count results', '$count نتيجة');
  String get noBooksFound => _t('No books found', 'لم يتم العثور على كتب');
  String get clearFilters => _t('Clear filters', 'مسح التصفية');

  // Book Details
  String get bookDetails => _t('Book Details', 'تفاصيل الكتاب');
  String get published => _t('Published', 'النشر');
  String get availability => _t('Availability', 'التوفر');
  String available(int avail, int total) => _t('$avail of $total available', '$avail من $total متاح');
  String get aboutThisBook => _t('About this book', 'عن هذا الكتاب');
  String get checkoutBook => _t('Checkout Book', 'استعارة الكتاب');
  String get alreadyCheckedOut => _t('Already Checked Out', 'تم الاستعارة');
  String get currentlyUnavailable => _t('Currently Unavailable', 'غير متاح حاليا');
  String get reviews => _t('Reviews', 'التقييمات');
  String get writeReview => _t('Write a Review', 'اكتب تقييما');
  String get addReview => _t('Add Review', 'إضافة تقييم');
  String get writeYourReview => _t('Write your review...', 'اكتب تقييمك...');
  String get cancel => _t('Cancel', 'إلغاء');
  String get submit => _t('Submit', 'إرسال');
  String get deleteReview => _t('Delete Review', 'حذف التقييم');
  String get deleteReviewConfirm => _t('Are you sure you want to delete this review?', 'هل أنت متأكد من حذف هذا التقييم؟');
  String get delete => _t('Delete', 'حذف');
  String get noReviews => _t('No reviews yet. Be the first!', 'لا توجد تقييمات بعد. كن أول من يقيم!');
  String get removeFromFavorites => _t('Remove from favorites', 'إزالة من المفضلة');
  String get addToFavorites => _t('Add to favorites', 'إضافة للمفضلة');

  // Borrow
  String borrowBook(String title) => _t('Borrow "$title"', 'استعارة "$title"');
  String get from => _t('From', 'من');
  String get returnBy => _t('Return by', 'الإرجاع قبل');
  String get submitBorrowRequest => _t('Submit Borrow Request', 'إرسال طلب الاستعارة');
  String get pendingApproval => _t('Pending Approval', 'في انتظار الموافقة');
  String get withYou => _t('With You', 'معك');
  String get overdue => _t('Overdue', 'متأخر');
  String get returnBook => _t('Return Book', 'إرجاع الكتاب');
  String get noBooksCheckedOut => _t('No books checked out', 'لا توجد كتب مستعارة');
  String get startExploring => _t('Start exploring our catalog to find\nyour next great read!', 'ابدأ باستكشاف كتالوجنا للعثور على\nقراءتك القادمة!');
  String booksCount(int count) => _t('$count book${count != 1 ? 's' : ''}', '$count كتاب');

  // Rooms
  String get studyRooms => _t('Study Rooms', 'غرف الدراسة');
  String get availableRooms => _t('Available Rooms', 'الغرف المتاحة');
  String get myReservations => _t('My Reservations', 'حجوزاتي');
  String get noRooms => _t('No rooms available at the moment.', 'لا توجد غرف متاحة حاليا.');
  String get failedLoadRooms => _t('Failed to load rooms', 'فشل تحميل الغرف');
  String get retry => _t('Retry', 'إعادة المحاولة');
  String get noReservations => _t('No reservations', 'لا توجد حجوزات');
  String reserveRoom(String name) => _t('Reserve $name', 'حجز $name');
  String get selectDate => _t('Select a date', 'اختر تاريخا');
  String get date => _t('Date', 'التاريخ');
  String get startTime => _t('Start Time', 'وقت البدء');
  String get endTime => _t('End Time', 'وقت الانتهاء');
  String get selectStartTime => _t('Select start time', 'اختر وقت البدء');
  String get selectEndTime => _t('Select end time', 'اختر وقت الانتهاء');
  String get confirmBooking => _t('Confirm Booking', 'تأكيد الحجز');
  String get cancelReservation => _t('Cancel Reservation', 'إلغاء الحجز');
  String get approved => _t('Approved', 'مقبول');
  String get rejected => _t('Rejected', 'مرفوض');
  String get pending => _t('Pending', 'قيد الانتظار');

  // Profile
  String memberSince(String date) => _t('Member since $date', 'عضو منذ $date');
  String get yourStatistics => _t('Your Statistics', 'إحصائياتك');
  String get checkedOut => _t('Checked Out', 'مستعار');
  String get favorites => _t('Favorites', 'المفضلة');
  String get darkMode => _t('Dark Mode', 'الوضع الداكن');
  String get language => _t('Language', 'اللغة');
  String get arabic => _t('العربية', 'العربية');
  String get english => _t('English', 'English');
  String get logOut => _t('Log Out', 'تسجيل الخروج');

  // Notifications
  String get notifications => _t('Notifications', 'الإشعارات');
  String get noNotifications => _t('No notifications', 'لا توجد إشعارات');

  // Chat
  String get libraryAssistant => _t('Library Assistant', 'مساعد المكتبة');
  String get chatGreeting => _t(
      'Hi! I\'m the library assistant. Ask me about books — titles, authors, availability, categories, and more.',
      'مرحبا! أنا مساعد المكتبة. اسألني عن الكتب — العناوين والمؤلفين والتوفر والأقسام وغيرها.');
  String get askAboutBooks => _t('Ask about books...', 'اسأل عن الكتب...');
  String get thinking => _t('Thinking...', 'جارٍ التفكير...');
  String get howManyBooks => _t('How many books do you have?', 'كم عدد الكتب لديكم؟');
  String get showTopRated => _t('Show me top rated books', 'أرني الكتب الأعلى تقييما');
  String get whatCategories => _t('What categories are available?', 'ما الأقسام المتاحة؟');
  String get haveManagement => _t('Do you have management books?', 'هل لديكم كتب إدارة؟');
  String get showAvailableCS => _t('Show available CS books', 'أرني كتب الحاسبات المتاحة');
}
