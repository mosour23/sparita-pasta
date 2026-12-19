/// Arabic text for order status, ordering hours, reorder and the admin
/// dashboard. Kept apart from the main map in `app_localizations.dart` so
/// features built at the same time don't edit the same lines.
/// `AppLocalizations.text` looks here when the main map has no entry.
const Map<String, String> operationsArabic = {
  // Order status
  'Received': 'تم الاستلام',
  'Confirmed': 'مؤكد',
  'Preparing': 'قيد التحضير',
  'Ready': 'جاهز',
  'Out for delivery': 'في الطريق إليك',
  'Completed': 'مكتمل',
  'Cancelled': 'ملغى',
  'The restaurant has received your order.': 'استلم المطعم طلبك.',
  'The restaurant has accepted your order.': 'قبل المطعم طلبك.',
  'The kitchen is preparing your order.': 'المطبخ يحضّر طلبك الآن.',
  'Your order is ready and will leave soon.':
      'طلبك جاهز وسيخرج للتوصيل قريبًا.',
  'Your order is ready. Come to the branch and we will bring it to your car.':
      'طلبك جاهز. تعال إلى الفرع وسنحضره إلى سيارتك.',
  'Your order is ready to collect.': 'طلبك جاهز للاستلام.',
  'Your order is ready and is on its way to your table.':
      'طلبك جاهز وفي الطريق إلى طاولتك.',
  'Your order is on the way.': 'طلبك في الطريق إليك.',
  'Enjoy your meal!': 'بالعافية!',
  'This order was cancelled. Contact the branch if you have questions.':
      'تم إلغاء هذا الطلب. تواصل مع الفرع إذا كان لديك سؤال.',

  // My orders and reorder
  'My orders': 'طلباتي',
  'Track my order': 'تتبع طلبي',
  'Track and reorder': 'تتبع الطلبات وأعد الطلب',
  'See where your order is, or order a past one again':
      'اعرف أين وصل طلبك، أو اطلب طلبًا سابقًا مرة أخرى',
  'Could not load your orders': 'تعذر تحميل طلباتك',
  'Please check your connection and try again.':
      'تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
  'Demo: these orders stay on this phone. Nothing is sent to the restaurant. Change a status in Admin > Orders to see it update here.':
      'تجريبي: هذه الطلبات محفوظة على هذا الهاتف فقط ولا تُرسل إلى المطعم. غيّر الحالة من إدارة المطعم > الطلبات لترى التحديث هنا.',
  'No orders yet': 'لا توجد طلبات بعد',
  'Orders you place from this phone appear here, so you can follow them and order again.':
      'تظهر هنا الطلبات التي ترسلها من هذا الهاتف، لتتابعها وتطلبها مرة أخرى.',
  'In progress': 'قيد التنفيذ',
  'Past orders': 'الطلبات السابقة',
  'Order again': 'اطلب مرة أخرى',
  'None of these dishes are available right now.':
      'لا يتوفر أي من هذه الأطباق الآن.',

  // Ordering hours
  'This branch is closed right now': 'هذا الفرع مغلق الآن',
  'Orders are paused for now. Please try again later.':
      'استقبال الطلبات متوقف مؤقتًا. يرجى المحاولة لاحقًا.',
  'Please try again later or choose another branch.':
      'يرجى المحاولة لاحقًا أو اختيار فرع آخر.',
  'Ordering hours': 'ساعات الطلب',
  'Ordering hours saved.': 'تم حفظ ساعات الطلب.',
  'Orders paused': 'الطلبات متوقفة',
  'Takes orders at any time': 'يستقبل الطلبات في أي وقت',
  'Open now': 'مفتوح الآن',
  'Closed now': 'مغلق الآن',
  'Pause orders now': 'إيقاف الطلبات الآن',
  'Customers cannot order from this branch until you turn this off.':
      'لا يستطيع العملاء الطلب من هذا الفرع حتى توقف هذا الخيار.',
  'Take orders only during set hours': 'استقبال الطلبات في ساعات محددة فقط',
  'Saudi time. Checkout stops taking orders outside these hours.':
      'بتوقيت السعودية. لا يقبل التطبيق الطلبات خارج هذه الساعات.',
  'Off: this branch takes orders at any time.':
      'متوقف: يستقبل هذا الفرع الطلبات في أي وقت.',
  'A closing time after midnight, such as 3:00 AM, counts for the night of that day. The same opening and closing time means open 24 hours.':
      'وقت الإغلاق بعد منتصف الليل، مثل ٣:٠٠ ص، يُحسب لليلة ذلك اليوم. نفس وقت الفتح والإغلاق يعني مفتوحًا ٢٤ ساعة.',
  'Opens at': 'يفتح الساعة',
  'Closes at': 'يغلق الساعة',
  'Open': 'مفتوح',
  'Closed': 'مغلق',
  'From': 'من',
  'To': 'إلى',
  'Use for every day': 'استخدمها لكل الأيام',
  'Cancel': 'إلغاء',
  'Save': 'حفظ',

  // Dashboard
  'Dashboard': 'لوحة المتابعة',
  'Could not load the dashboard': 'تعذر تحميل لوحة المتابعة',
  'Sample figures for the demo. Real figures appear here once orders arrive.':
      'أرقام تجريبية للعرض. تظهر الأرقام الحقيقية هنا عند وصول الطلبات.',
  'Today': 'اليوم',
  'Yesterday': 'أمس',
  'Sales today': 'مبيعات اليوم',
  'Orders today': 'طلبات اليوم',
  'Average order': 'متوسط الطلب',
  'In progress now': 'قيد التنفيذ الآن',
  'Orders not completed yet': 'طلبات لم تكتمل بعد',
  'Last 7 days': 'آخر ٧ أيام',
  'Last 30 days': 'آخر ٣٠ يومًا',
  'This month': 'هذا الشهر',
  'Last month': 'الشهر الماضي',
  'Choose dates': 'اختر التواريخ',
  'Best sellers, last 7 days': 'الأكثر مبيعًا، آخر ٧ أيام',
  'No orders in the last 7 days.': 'لا توجد طلبات في آخر ٧ أيام.',
  'Busy hours, last 7 days': 'أوقات الازدحام، آخر ٧ أيام',
  'Order types, last 30 days': 'أنواع الطلبات، آخر ٣٠ يومًا',
  'No orders in the last 30 days.': 'لا توجد طلبات في آخر ٣٠ يومًا.',
  'Ratings and bookings': 'التقييمات والحجوزات',
  'Average rating': 'متوسط التقييم',
  'Low ratings': 'تقييمات منخفضة',
  '1 or 2 stars. Read them in Ratings.':
      'نجمة أو نجمتان. اقرأها في تبويب التقييمات.',
  'Bookings today': 'حجوزات اليوم',
  'Upcoming bookings': 'الحجوزات القادمة',
  'Make a report': 'إنشاء تقرير',
  'Branch': 'الفرع',
  'All branches': 'كل الفروع',
  'No branch': 'بدون فرع',
  'Order type': 'نوع الطلب',
  'All order types': 'كل أنواع الطلبات',
  'Show by': 'عرض حسب',
  'Day': 'اليوم',
  'Week': 'الأسبوع',
  'Month': 'الشهر',
  'Hour of the day': 'ساعة اليوم',
  'Day of the week': 'يوم الأسبوع',
  'Dish': 'الطبق',
  'Payment method': 'طريقة الدفع',
  'Status': 'الحالة',
  'Sales': 'المبيعات',
  'Orders': 'الطلبات',
  'Dishes sold': 'الأطباق المباعة',
  'Sales (SAR)': 'المبيعات (ر.س)',
  'Average order (SAR)': 'متوسط الطلب (ر.س)',
  'Sales include VAT and count every order that was not cancelled.':
      'المبيعات تشمل الضريبة وتحسب كل طلب لم يُلغَ.',
  'No orders match this report.': 'لا توجد طلبات تطابق هذا التقرير.',
  'Could not make this report. Please try again.':
      'تعذر إنشاء هذا التقرير. يرجى المحاولة مرة أخرى.',
  'Copy for Excel': 'نسخ لبرنامج إكسل',
  'Report copied. Paste it into Excel, Google Sheets or a message.':
      'تم نسخ التقرير. الصقه في إكسل أو جداول جوجل أو في رسالة.',
  'Visa / Mastercard': 'فيزا / ماستركارد',
};
