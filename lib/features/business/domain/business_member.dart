import 'business.dart';

/// İşletmedeki yetki. [dbValue], `business_members.rol` sütunundaki değerdir.
enum BusinessRole {
  sahip('sahip'),
  calisan('calisan');

  const BusinessRole(this.dbValue);

  final String dbValue;
}

/// Kullanıcının bir işletmeye üyeliği (`business_members` satırı).
class BusinessMember {
  const BusinessMember({
    required this.userId,
    required this.businessId,
    required this.role,
  });

  final String userId;
  final String businessId;
  final BusinessRole role;
}

/// Kullanıcının üyesi olduğu işletme ve oradaki rolü.
class MyBusiness {
  const MyBusiness({required this.business, required this.role});

  final Business business;
  final BusinessRole role;
}
