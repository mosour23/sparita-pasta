import 'package:flutter/widgets.dart';

class AppLocalizations {
  const AppLocalizations(this.locale);

  final Locale locale;

  bool get isArabic => locale.languageCode == 'ar';

  String text(String english) =>
      isArabic ? _arabic[english] ?? english : english;

  String cravingQuestion(String firstName) => isArabic
      ? 'ما الذي تشتهيه يا $firstName؟'
      : 'What are you craving, $firstName?';

  String addedToCart(String itemName) =>
      isArabic ? 'تمت إضافة $itemName إلى السلة' : '$itemName added to cart';

  String pointsToBeEarned(int points) => isArabic
      ? 'النقاط التي ستكسبها: $points'
      : 'Points to be earned: $points';

  String availablePoints(int points) =>
      isArabic ? 'النقاط المتاحة: $points' : 'Available points: $points';

  String pointsUntilReward(int points) => isArabic
      ? 'تبقّى $points نقطة للمكافأة التالية'
      : '$points pts to your next reward';

  String orderPlacedMessage(int earnedPoints) => isArabic
      ? 'يجري تجهيز طلبك. لقد كسبت $earnedPoints نقطة ولاء.'
      : 'Your order is being prepared. You earned $earnedPoints loyalty points.';

  String placeOrder(String price) =>
      isArabic ? 'تأكيد الطلب · $price' : 'Place Order · $price';

  String contactComingSoon(String label) => isArabic
      ? 'ستتوفر ميزة $label بعد إعداد روابط التواصل.'
      : '$label will open when contact links are configured.';

  String loyaltyActionMessage(String rewardName, {required bool redeemed}) {
    if (isArabic) {
      return redeemed
          ? 'تم استبدال $rewardName بنجاح.'
          : 'لا تملك نقاطًا كافية لاستبدال $rewardName بعد.';
    }
    return redeemed
        ? '$rewardName redeemed successfully.'
        : 'You do not have enough points for $rewardName yet.';
  }

  String rewardProgress(bool canRedeemMeal, int pointsNeeded) {
    if (isArabic) {
      return canRedeemMeal
          ? 'لديك نقاط كافية للحصول على وجبة مجانية!'
          : 'تبقّى $pointsNeeded نقطة للمكافأة التالية';
    }
    return canRedeemMeal
        ? 'You have enough points for a Free Meal!'
        : '$pointsNeeded pts to your next reward';
  }

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const Map<String, String> _arabic = {
    'Restaurant Ordering App': 'تطبيق طلب الطعام',
    'Sparita Pasta': 'سباريتا باستا',
    'What are you craving today?': 'ما الذي تشتهيه اليوم؟',
    'Restaurant profile and support': 'ملف المطعم والدعم',
    'Search dishes, categories...': 'ابحث عن الأطباق أو الفئات...',
    'Categories': 'الفئات',
    'Popular Near You': 'الأكثر طلبًا بالقرب منك',
    'Menu Items': 'أصناف القائمة',
    'No popular items in this category yet.':
        'لا توجد أطباق شائعة في هذه الفئة بعد.',
    'See all': 'عرض الكل',
    "Chef's Picks": 'مختارات الشيف',
    "CHEF'S PICK": 'اختيار الشيف',
    'Chef Picks': 'مختارات الشيف',
    'Search dishes': 'ابحث عن الأطباق',
    'Search by dish name': 'ابحث باسم الطبق',
    'No dishes found.': 'لم يتم العثور على أطباق.',
    'Your Cart': 'سلة التسوق',
    'Kitchen Notes / Special Instructions': 'ملاحظات المطبخ / تعليمات خاصة',
    'No onions, extra spicy': 'بدون بصل، حار جدًا',
    'Total Price': 'السعر الإجمالي',
    'Proceed to Checkout': 'المتابعة إلى الدفع',
    'Remove item': 'إزالة الصنف',
    'Special instructions': 'تعليمات خاصة',
    'Your cart is empty': 'سلتك فارغة',
    'Add something delicious from the menu.': 'أضف شيئًا لذيذًا من القائمة.',
    'Browse Menu': 'تصفح القائمة',
    'Checkout': 'إتمام الطلب',
    'Demo checkout': 'طلب تجريبي',
    'Demo preview only. Orders are not sent and payments are not taken.':
        'عرض تجريبي فقط. لا تُرسل الطلبات ولا تتم أي عمليات دفع.',
    'Demo order created': 'تم إنشاء طلب تجريبي',
    'Demo only: this order was not sent to the restaurant and no payment was taken.':
        'تجريبي فقط: لم يُرسل الطلب إلى المطعم ولم يتم تحصيل أي مبلغ.',
    'Demo reference': 'الرقم التجريبي',
    'Order type': 'نوع الطلب',
    'Contact details': 'بيانات التواصل',
    'Full name': 'الاسم الكامل',
    'Contact phone': 'رقم التواصل',
    'Delivery address': 'عنوان التوصيل',
    'Delivery fee': 'رسوم التوصيل',
    'Not configured (excluded)': 'غير محددة (مستثناة)',
    'Order note': 'ملاحظة الطلب',
    'Street and building': 'الشارع ورقم المبنى',
    'District / area': 'الحي / المنطقة',
    'Restaurant branch': 'فرع المطعم',
    'Choose a branch': 'اختر الفرع',
    'Directions': 'الاتجاهات',
    'Payment at handoff': 'الدفع عند الاستلام',
    'Card at handoff': 'بطاقة عند الاستلام',
    'This demo does not collect card details or take payment.':
        'هذا العرض لا يجمع بيانات البطاقة ولا يستقبل أي دفعة.',
    'Sample balance; no account is connected.':
        'رصيد تجريبي؛ لا يوجد حساب عميل مرتبط.',
    'Delivery fee is not configured; the total excludes it.':
        'رسوم التوصيل غير محددة في العرض؛ الإجمالي لا يشملها.',
    'Order summary': 'ملخص الطلب',
    'Create Demo Order': 'إنشاء طلب تجريبي',
    'Order placed successfully': 'تم إرسال الطلب بنجاح',
    'Back to Home': 'العودة إلى الرئيسية',
    'Delivery or Pickup': 'التوصيل أو الاستلام',
    'Delivery': 'توصيل',
    'Bring your order to your location': 'سنوصّل طلبك إلى موقعك',
    'Personal Pickup': 'استلام من المطعم',
    'Collect your order from the restaurant': 'استلم طلبك من المطعم',
    'Car Pickup': 'استلام من السيارة',
    'We will bring it to your parked car': 'سنحضر الطلب إلى سيارتك المتوقفة',
    'Payment Method': 'طريقة الدفع',
    'Cash': 'نقدًا',
    'Mada': 'مدى',
    'Mada card number': 'رقم بطاقة مدى',
    'MM / YY': 'الشهر / السنة',
    'CVV': 'رمز التحقق CVV',
    'Loyalty Points': 'نقاط الولاء',
    'Earn 1 point for every SAR 10 spent.':
        'اكسب نقطة مقابل كل 10 ريالات تنفقها.',
    '100 points redeemed': 'تم استبدال 100 نقطة',
    '100 Points Redeemed': 'تم استبدال 100 نقطة',
    'Redeem 100 points for SAR 10 off': 'استبدل 100 نقطة بخصم 10 ريالات',
    'Subtotal': 'المجموع الفرعي',
    'Loyalty discount': 'خصم الولاء',
    'Total': 'الإجمالي',
    'Required': 'مطلوب',
    'Add to Cart': 'أضف إلى السلة',
    'Options': 'الخيارات',
    'Sample options for this demo. Availability and extra prices must be confirmed by the restaurant.':
        'خيارات توضيحية لهذا العرض. يجب تأكيد توفرها وأسعار الإضافات مع المطعم.',
    'Pasta style': 'نوع الباستا',
    'Penne': 'بيني',
    'Fettuccine': 'فيتوتشيني',
    'Spaghetti': 'سباغيتي',
    'Sauce preference': 'اختيار الصلصة',
    'Creamy sauce': 'صلصة كريمية',
    'Red sauce': 'صلصة حمراء',
    'Pesto sauce': 'صلصة بيستو',
    'Optional extras': 'إضافات اختيارية',
    'Extra cheese': 'جبن إضافي',
    'Extra chicken': 'دجاج إضافي',
    'Extra shrimp': 'روبيان إضافي',
    'Allergen information is not available yet.':
        'معلومات مسببات الحساسية غير متوفرة حاليًا.',
    'Please contact the restaurant directly before ordering if you have an allergy.':
        'إذا كانت لديك حساسية، يرجى التواصل مع المطعم مباشرة قبل الطلب.',
    'Could not open this link.': 'تعذر فتح هذا الرابط.',
    'Car Type': 'نوع السيارة',
    'Car Color': 'لون السيارة',
    'License Plate': 'لوحة السيارة',
    'Restaurant Profile': 'ملف المطعم',
    'Language': 'اللغة',
    'Choose app language': 'اختر لغة التطبيق',
    'English': 'English',
    'Arabic': 'العربية',
    'About the Restaurant': 'عن المطعم',
    'Authentic Italian pasta with the warmth of Saudi hospitality. Hail, since 2020.':
        'باستا إيطالية أصيلة بدفء الضيافة السعودية. حائل، منذ ٢٠٢٠.',
    'Branches & Locations': 'الفروع والمواقع',
    'Al-Nuqra Branch': 'فرع النقرة',
    'Fahd Al Ali Al Arifi, Al-Nuqra, Hail': 'فهد العلي العريفي، النقرة، حائل',
    'Al-Suwaifla Branch': 'فرع السويفلة',
    'HP8H+3R3, Al-Suwaifla, Hail': 'HP8H+3R3، السويفلة، حائل',
    'Open daily, 2:00 PM - 3:00 AM': 'مفتوح يوميًا، ٢:٠٠ ظهرًا - ٣:٠٠ صباحًا',
    '054 771 6126': '054 771 6126',
    '050 913 1971': '050 913 1971',
    'Follow Us': 'تابعنا',
    'Contact the restaurant': 'تواصل مع المطعم',
    'Call or message the Al-Nuqra branch for help.':
        'اتصل بفرع النقرة أو راسله للحصول على المساعدة.',
    'Call Al-Nuqra': 'اتصل بفرع النقرة',
    'WhatsApp Al-Nuqra': 'واتساب فرع النقرة',
    'Call': 'اتصال',
    'WhatsApp': 'واتساب',
    'Need a hand?': 'هل تحتاج إلى مساعدة؟',
    'Our support team is ready to help with your order.':
        'فريق الدعم جاهز لمساعدتك في طلبك.',
    'Call Support': 'اتصل بالدعم',
    'Authentic Italian pasta, Saudi hospitality.':
        'باستا إيطالية أصيلة بدفء الضيافة السعودية.',
    'Instagram': 'إنستغرام',
    'Snapchat': 'سناب شات',
    'TikTok': 'تيك توك',
    'Your Rewards': 'مكافآتك',
    'DEMO': 'تجريبي',
    'Sample points balance; not linked to a customer account.':
        'رصيد نقاط تجريبي غير مرتبط بحساب عميل.',
    'points': 'نقطة',
    'Free Delivery': 'توصيل مجاني',
    'Free Meal': 'وجبة مجانية',
    'Sandwiches': 'ساندويتشات',
    'Pizza': 'بيتزا',
    'Appetizers': 'مقبلات',
    'Pasta': 'باستا',
    'Drinks': 'مشروبات',
    "Chef's Pick": 'اختيار الشيف',
    'CHEF PICK': 'اختيار الشيف',
    'Caesar Salad': 'سلطة سيزر',
    'Fresh romaine, parmesan, croutons, and Caesar dressing':
        'خس روماني طازج مع البارميزان والخبز المحمص وصلصة السيزر',
    'Crispy romaine, parmesan, signature dressing':
        'خس روماني مقرمش، بارميزان، وتتبيلة خاصة',
    'Margherita': 'بيتزا مارغريتا',
    'Tomato sauce, mozzarella, and fresh basil':
        'صلصة طماطم، موزاريلا، وريحان طازج',
    'Sparita Chicken Sandwich': 'ساندويتش دجاج سباريتا',
    'Seasoned chicken, fresh greens, signature sauce':
        'دجاج متبل، خضروات طازجة، وصلصة خاصة',
    'Creamy Green Pasta': 'باستا خضراء كريمية',
    'Penne, creamy herb sauce, parmesan, cherry tomato':
        'بيني بصلصة الأعشاب الكريمية والبارميزان وطماطم كرزية',
    'Pepperoni Pizza': 'بيتزا بيبروني',
    'Tomato sauce, mozzarella, and spicy pepperoni':
        'صلصة طماطم، موزاريلا، وبيبروني حار',
    'Veggie Pizza': 'بيتزا بالخضروات',
    'Fresh vegetables, tomato sauce, and mozzarella':
        'خضروات طازجة، صلصة طماطم، وموزاريلا',
    '4 Cheese Pizza': 'بيتزا بأربعة أنواع من الجبن',
    'Four-cheese blend with tomato sauce':
        'مزيج من أربعة أنواع جبن مع صلصة الطماطم',
    'Mushroom Pizza': 'بيتزا بالفطر',
    'Mushrooms, tomato sauce, and mozzarella': 'فطر، صلصة طماطم، وموزاريلا',
    'Cream Mushroom Pizza': 'بيتزا كريمة الفطر',
    'Creamy mushroom sauce, mozzarella, and herbs':
        'صلصة فطر كريمية، موزاريلا، وأعشاب',
    'Mixed Pasta': 'باستا مشكلة',
    'A creamy mix of pasta, seasoned chicken, shrimp, and vegetables':
        'تشكيلة كريمية من الباستا والدجاج المتبل والروبيان والخضروات',
    'Pesto Pasta': 'باستا بيستو',
    'Pasta tossed in aromatic basil pesto':
        'باستا ممزوجة بصلصة بيستو الريحان العطرية',
    'Sparita Signature Pasta': 'باستا سباريتا الخاصة',
    'Sparita house pasta with signature sauce':
        'باستا سباريتا الخاصة بصلصتها المميزة',
    'Red Sauce Pasta': 'باستا بالصلصة الحمراء',
    'Pasta with rich tomato red sauce': 'باستا بصلصة طماطم حمراء غنية',
    'Cheetos Pasta': 'باستا شيتوس',
    'Creamy pasta topped with crunchy spicy cheese Cheetos':
        'باستا كريمية مغطاة بقطع شيتوس حارة ومقرمشة بنكهة الجبن',
    'Chicken Dynamite Pizza': 'بيتزا ديناميت الدجاج',
    'Neapolitan pizza topped with chicken dynamite':
        'بيتزا نابوليتانا مغطاة بدجاج الديناميت',
    'Chicken Pesto Pizza': 'بيتزا بيستو الدجاج',
    'Neapolitan pizza topped with chicken pesto':
        'بيتزا نابوليتانا مغطاة بالدجاج والبيستو',
    'Three Cheese Pasta': 'باستا بثلاثة أنواع من الجبن',
    'Creamy pasta made with three rich cheeses':
        'باستا كريمية محضّرة بثلاثة أنواع غنية من الجبن',
    'Foil-Baked Pasta': 'باستا مخبوزة بورق القصدير',
    'Oven-baked pasta sealed for rich flavor':
        'باستا مخبوزة في الفرن ومحكمة للحفاظ على نكهتها الغنية',
    'Smoked Foil-Baked Pasta': 'باستا مدخنة مخبوزة بورق القصدير',
    'Smoked oven-baked pasta with a savory finish':
        'باستا مدخنة مخبوزة في الفرن بنكهة شهية',
    'Shrimp Fajita': 'فاهيتا الروبيان',
    'Seasoned shrimp with fresh fajita vegetables':
        'روبيان متبل مع خضروات فاهيتا طازجة',
    'Dynamite Shrimp': 'روبيان ديناميت',
    'Crispy shrimp with a bold creamy sauce':
        'روبيان مقرمش مع صلصة كريمية غنية',
    'Shanghai Shrimp': 'روبيان شنغهاي',
    'Seasoned shrimp with Shanghai-style flavors': 'روبيان متبل بنكهات شنغهاي',
    'Shanghai Chicken': 'دجاج شنغهاي',
    'Crispy chicken with sweet and spicy Shanghai sauce':
        'دجاج مقرمش بصلصة شنغهاي الحلوة والحارة',
    'Tender chicken with Shanghai-style seasoning': 'دجاج طري بتتبيلة شنغهاي',
    'BBQ Shrimp': 'روبيان باربكيو',
    'Shrimp glazed with Sparita BBQ sauce': 'روبيان مغطى بصلصة باربكيو سباريتا',
    'Chicken Fajita': 'فاهيتا الدجاج',
    'Seasoned chicken with fresh fajita vegetables':
        'دجاج متبل مع خضروات فاهيتا طازجة',
    'BBQ Chicken': 'دجاج باربكيو',
    'Tender chicken with Sparita BBQ sauce': 'دجاج طري مع صلصة باربكيو سباريتا',
    'Chicken Pasta Salad': 'سلطة الدجاج والباستا',
    'Chicken and pasta with fresh salad ingredients':
        'دجاج وباستا مع مكونات سلطة طازجة',
    'Chicken Puree': 'هريس الدجاج',
    'Smooth chicken puree prepared Sparita-style':
        'هريس دجاج ناعم على طريقة سباريتا',
    'Grape Leaves Fatteh': 'فتة ورق العنب',
    'Grape leaves with creamy fatteh toppings':
        'ورق عنب مع إضافات الفتة الكريمية',
    'Mac & Cheese': 'ماك آند تشيز',
    'Creamy macaroni baked with rich cheese': 'معكرونة كريمية مخبوزة بجبن غني',
    'Shrimp Basket': 'سلة الروبيان',
    'Crispy shrimp served in a generous basket':
        'روبيان مقرمش يُقدّم في سلة كبيرة',
    'Potato Wedges': 'بطاطس ودجز',
    'Golden seasoned potato wedges': 'شرائح بطاطس ذهبية متبلة',
    'Water': 'ماء',
    'Refreshing bottled water': 'مياه معبأة منعشة',
    'Pepsi': 'بيبسي',
    'Chilled Pepsi': 'بيبسي بارد',
    '7up': 'سفن أب',
    'Chilled 7up': 'سفن أب بارد',
    'Mirinda': 'ميرندا',
    'Chilled Mirinda': 'ميرندا باردة',
    'Mountain Dew': 'ماونتن ديو',
    'Chilled Mountain Dew': 'ماونتن ديو بارد',
    'Lipton': 'ليبتون',
    'Chilled Lipton iced tea': 'شاي ليبتون مثلج',
    'Mystery Box': 'الصندوق المفاجأة',
    '3 Sandwiches, 1 Meal, 1 Drink surprise!':
        'مفاجأة من 3 ساندويتشات ووجبة ومشروب!',
    'Family Box': 'صندوق العائلة',
    'Combo feast for the whole family, 8+ servings':
        'وجبة عائلية تكفي 8 أشخاص أو أكثر',
    "Chef's Special": 'اختيار الشيف',
    'Premium seasonal creation by our master chefs':
        'طبق موسمي مميز من إعداد أمهر طهاتنا',
    'National Day Offer': 'عرض اليوم الوطني',
    'Exclusive celebration combo with special pride':
        'وجبة احتفالية مميزة بمناسبة اليوم الوطني',
  };
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'ar';

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

extension AppLocalizationsContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
