import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geocoding/geocoding.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/routes/app_routes.dart';
import '../../../core/services/location_service.dart';
import '../../../core/storage/secure_storage_service.dart';
import '../../../core/storage/storage_service.dart';
import '../../../core/widgets/app_dotted_border.dart';
import '../../../core/widgets/app_toast.dart';
import '../../partner/controllers/partner_home_controller.dart';
import '../controllers/seller_controller.dart';
import '../data/property_ai_description_helper.dart';
import 'map_picker_screen.dart';

// ============================================================================
// DATA MODELS FOR ADD PROPERTY FLOW
// ============================================================================

class AreaDetailRow {
  final TextEditingController sizeCtrl;
  String unit;
  String type;
  bool isPrimary;

  AreaDetailRow({
    String size = '',
    this.unit = 'Sq. Ft.',
    this.type = 'Built-up Area',
    this.isPrimary = false,
  }) : sizeCtrl = TextEditingController(text: size);

  void dispose() {
    sizeCtrl.dispose();
  }

  Map<String, dynamic> toJson() => {
        'size': sizeCtrl.text.trim(),
        'unit': unit,
        'type': type,
        'isPrimary': isPrimary,
      };
}

class CustomFurnishingItem {
  final String name;
  int quantity;
  CustomFurnishingItem(this.name, this.quantity);

  Map<String, dynamic> toJson() => {'name': name, 'quantity': quantity};
}

// ============================================================================
// MAIN WIDGET: ADD PROPERTY FLOW SCREEN (SELLER & AGENT COMPATIBLE)
// ============================================================================

class AddPropertyFlowScreen extends StatefulWidget {
  const AddPropertyFlowScreen({super.key});

  @override
  State<AddPropertyFlowScreen> createState() => _AddPropertyFlowScreenState();
}

class _AddPropertyFlowScreenState extends State<AddPropertyFlowScreen> {
  // ---- Colors & Theme ------------------------------------------------------
  static const Color _green = Color(0xFF0B7A4B);
  static const Color _greenLight = Color(0xFFEAF7F1);
  static const Color _navy = Color(0xFF0F2544);
  static const Color _grey = Color(0xFF64748B);
  static const Color _border = Color(0xFFE2E8F0);
  static const Color _bgGrey = Color(0xFFF8FAFC);

  static const int _totalSteps = 6; // 0..5, 6 = success
  int _currentStep = 0;

  late final SellerController _controller;
  final ImagePicker _imagePicker = ImagePicker();

  // Role resolution
  bool _isPartnerFlow = false;
  bool _isEditingActive = false;
  String? _assignedPropertyId;

  // ==========================================================================
  // SECTION 1: PROPERTY CLASSIFICATION
  // ==========================================================================
  String _listingType = 'Sale'; // 'Sale' | 'Rent'
  String _buildingType = 'Residential'; // 'Residential' | 'Commercial'
  String _selectedPropertyType = 'Apartment';

  static const List<String> _residentialTypes = [
    'Apartment',
    'Villa',
    'Plot',
    'Builder Floor',
    'Penthouse',
    'Independent House',
  ];

  static const List<String> _commercialTypes = [
    'Office Space',
    'Office Space in IT/SEZ',
    'Shop',
    'Showroom',
    'Warehouse',
    'Land',
    'Industrial Plot',
    'Co-working Space',
  ];

  bool get _isPlot =>
      _selectedPropertyType.toLowerCase().contains('plot') ||
      _selectedPropertyType.toLowerCase().contains('land');

  bool get _isIndustrialPlot =>
      _selectedPropertyType.toLowerCase().contains('industrial') &&
      (_selectedPropertyType.toLowerCase().contains('plot') ||
          _selectedPropertyType.toLowerCase().contains('land'));

  bool get _isCommercialOffice =>
      _buildingType == 'Commercial' &&
      (_selectedPropertyType.toLowerCase().contains('office') ||
          _selectedPropertyType.toLowerCase().contains('co-working') ||
          _selectedPropertyType.toLowerCase().contains('coworking') ||
          _selectedPropertyType.toLowerCase().contains('it/sez'));

  bool get _isCommercialRetail =>
      _buildingType == 'Commercial' &&
      (_selectedPropertyType.toLowerCase().contains('shop') ||
          _selectedPropertyType.toLowerCase().contains('retail') ||
          _selectedPropertyType.toLowerCase().contains('showroom'));

  bool get _isWarehouse =>
      _buildingType == 'Commercial' &&
      !_isIndustrialPlot &&
      (_selectedPropertyType.toLowerCase().contains('warehouse') ||
          _selectedPropertyType.toLowerCase().contains('shed') ||
          _selectedPropertyType.toLowerCase().contains('industrial'));

  bool get _isVilla =>
      _buildingType == 'Residential' &&
      (_selectedPropertyType.toLowerCase().contains('villa') ||
       _selectedPropertyType.toLowerCase().contains('independent house') ||
       _selectedPropertyType.toLowerCase().contains('farmhouse'));

  bool get _isApartment =>
      !_isPlot && !_isVilla && !_isCommercialOffice && !_isCommercialRetail && !_isWarehouse;

  bool get _isPG => _selectedPropertyType == 'PG';

  // PG Specific Fields
  String _pgAvailableFor = 'All'; // 'Girls' | 'Boys' | 'All'
  static const List<String> _pgAvailableForOptions = ['Girls', 'Boys', 'All'];

  String _pgRoomType = 'Private Room'; // 'Private Room' | 'Twin Sharing' | 'Triple Sharing' | 'Quad Sharing'
  static const List<String> _pgRoomTypeOptions = ['Private Room', 'Twin Sharing', 'Triple Sharing', 'Quad Sharing'];

  String _pgFoodCharges = 'No'; // 'Yes' | 'No'
  static const List<String> _pgFoodChargesOptions = ['Yes', 'No'];

  // ==========================================================================
  // SECTION 2: LOCATION & PROJECT
  // ==========================================================================
  final List<String> _cityOptions = [
    'Ambala', 'Indore', 'Bhopal', 'Ahmedabad', 'Surat', 'Mumbai', 'Pune',
    'Delhi NCR', 'Bengaluru', 'Hyderabad', 'Jaipur', 'Lucknow', 'Chandigarh',
    'Kolkata', 'Chennai', 'Nagpur', 'Vadodara', 'Gurugram', 'Noida',
  ];
  String _city = 'Ambala';
  final TextEditingController _localityCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _pincodeCtrl = TextEditingController();
  final TextEditingController _stateCtrl = TextEditingController();
  final TextEditingController _landmarkCtrl = TextEditingController();
  bool _isGeocoding = false;
  bool _isFetchingCurrentLocation = false;
  double? _latitude;
  double? _longitude;

  static const List<String> _commonLocalitySuggestions = [
    'Sector 9', 'Sector 14', 'Sector 21', 'DLF Phase 1', 'DLF Phase 2',
    'Green Park', 'Model Town', 'Civil Lines', 'Cyber City', 'Golf Course Road',
    'Hiranandani Estate', 'Whitefield', 'Indiranagar', 'Koramangala',
    'Banjara Hills', 'Jubilee Hills', 'Malviya Nagar', 'Mansarovar',
    'Gomti Nagar', 'Aliganj', 'Super Corridor', 'SG Highway', 'Vesu',
  ];
  List<String> _matchedLocalities = [];

  // ==========================================================================
  // SECTION 3: PRICING & FINANCIALS
  // ==========================================================================
  final TextEditingController _priceCtrl = TextEditingController();
  String _priceBasis = 'All Inclusive'; // 'All Inclusive' | 'Base Price'
  String _priceUnit = '₹'; // '₹' | 'L' | 'Cr'

  // Price Advantages (Multi-select)
  static const List<String> _priceAdvantagesList = [
    'Affordable Price',
    'Urgent Sale',
    'Below Market Value',
    'Negotiable Price',
    'Best Price in Locality',
    'Quick Deal Preferred',
    'Distress Sale',
  ];
  final Set<String> _selectedPriceAdvantages = {};

  // Rental specific
  String _rentalPaymentFrequency = 'Per Month';
  final TextEditingController _maintenanceCtrl = TextEditingController();
  String _maintenanceBasis = 'Per Sq. Ft.';
  static const List<String> _maintenanceBasisOptions = ['Per Sq. Ft.', 'Per Month'];
  bool _maintenanceIncludedInPrice = false;

  // Security Deposit
  static const List<String> _securityDepositOptions = ['Zero Deposit', 'One Month', 'Two Months', 'Other'];
  String _securityDepositType = 'Zero Deposit';
  final TextEditingController _customDepositCtrl = TextEditingController();

  // Availability & Possession
  String _possessionStatus = 'Ready to Move'; // 'Ready to Move' | 'Under Construction'
  static const List<String> _possessionStatuses = ['Ready to Move', 'Under Construction'];

  String _saleTransactionType = 'Resale'; // 'Resale' | 'New Booking'
  static const List<String> _saleTransactionTypes = ['Resale', 'New Booking'];

  String _ownershipType = 'Free Hold'; // 'Free Hold' | 'Leasehold' | 'Power of Attorney'
  static const List<String> _ownershipTypes = ['Free Hold', 'Leasehold', 'Power of Attorney'];

  String _availableFrom = 'Immediately'; // 'Immediately' | 'Later'
  DateTime? _availableDate;

  // Suited For (Rent / PG)
  static const List<String> _suitedForList = ['Students', 'Working Professionals', 'Any'];
  final Set<String> _selectedSuitedFor = {};

  // ==========================================================================
  // SECTION 4: CONFIGURATION, AREA & SPACES
  // ==========================================================================
  String _selectedBhk = '2 BHK';
  static const List<String> _bhkList = [
    'Studio', '1 RK', '1 BHK', '1.5 BHK', '2 BHK', '2.5 BHK',
    '3 BHK', '3.5 BHK', '4 BHK', '5 BHK', '6 BHK', '6+ BHK',
  ];

  String _bathrooms = '2';
  String _balconies = '1';
  String _floor = '1';
  final TextEditingController _totalFloorsCtrl = TextEditingController();
  String _parking = '1';
  static const List<String> _parkingOptions = ['None', '1', '2', '3+'];

  // Dynamic Area Details
  final List<AreaDetailRow> _areaRows = [];
  static const List<String> _areaUnits = ['Sq. Ft.', 'Sq. Yd.', 'Sq. M.', 'Acre', 'Hectare'];
  static const List<String> _areaTypes = ['Built-up Area', 'Plot Area', 'Carpet Area', 'Super Built-up Area'];

  // Additional Spaces
  static const List<String> _additionalSpacesList = [
    'Prayer Room',
    'Servant Room',
    'Study Room',
    'Extra Room',
    'Basement',
    'Store Room',
    'Private Garden',
    'Private Pool',
    'Terrace',
  ];
  final Set<String> _selectedAdditionalSpaces = {};

  // Furnishing Status & Items
  String _furnishing = 'Semi-Furnished'; // 'Furnished' | 'Semi-Furnished' | 'Unfurnished'
  static const List<String> _furnishingStatuses = ['Furnished', 'Semi-Furnished', 'Unfurnished'];

  static const List<String> _furnishingItemsList = [
    'Water Purifier', 'Fan', 'Fridge', 'Exhaust Fan', 'Dining Table',
    'Geyser', 'Stove', 'Light', 'Curtains', 'Modular Kitchen',
    'TV', 'Chimney', 'AC', 'Bed', 'Wardrobe',
    'Sofa', 'Washing Machine', 'Microwave', 'Home Automation',
    'Smart Card Access', 'Solar Heater', 'Split AC', 'VRV AC',
  ];
  final Map<String, int> _furnishingQuantities = {};
  final List<CustomFurnishingItem> _customFurnishingItems = [];

  // ==========================================================================
  // SECTION 5: MEDIA & HIGHLIGHTS
  // ==========================================================================
  final List<File> _photos = [];
  File? _video;
  String? _videoName;

  // --- Plot / Land Specific Fields ---
  final TextEditingController _plotFrontWidthCtrl = TextEditingController();
  final TextEditingController _plotDepthLengthCtrl = TextEditingController();
  final TextEditingController _plotRoadWidthCtrl = TextEditingController();
  String _plotFacing = 'East';
  static const List<String> _facingOptions = [
    'East', 'North', 'North-East', 'West', 'South', 'North-West', 'South-East', 'South-West', 'N/A',
  ];
  bool _isCornerPlot = false;
  bool _hasBoundaryWall = false;
  bool _isGatedColony = false;
  String _openSides = '1';
  static const List<String> _openSidesOptions = ['1', '2', '3', '4'];
  String _constructionAllowedFloors = '3 Floors';
  static const List<String> _constructionAllowedOptions = [
    'Ground only', '1 Floor', '2 Floors', '3 Floors', '4+ Floors',
  ];

  // --- Commercial Office Specific Fields ---
  String _officeFitout = 'Fully Furnished';
  static const List<String> _officeFitoutOptions = ['Bare Shell', 'Warm Shell', 'Fully Furnished'];
  final TextEditingController _officeWorkstationsCtrl = TextEditingController();
  final TextEditingController _officeCabinsCtrl = TextEditingController();
  bool _hasMeetingRooms = true;
  String _pantryType = 'Dry';
  static const List<String> _pantryTypeOptions = ['None', 'Dry', 'Wet'];
  String _officeWashrooms = 'Private';
  static const List<String> _officeWashroomOptions = ['Private', 'Shared', 'Both'];

  // --- Commercial Retail / Shop / Showroom Specific Fields ---
  final TextEditingController _retailFrontageCtrl = TextEditingController();
  String _retailFloorLocation = 'Ground Floor';
  static const List<String> _retailFloorOptions = [
    'Lower Ground', 'Ground Floor', '1st Floor', '2nd Floor', '3rd+ Floor',
  ];
  final Set<String> _retailSuitableFor = {'Retail Store', 'Showroom'};
  static const List<String> _retailSuitableForOptions = [
    'Retail Store', 'Showroom', 'Clinic / Hospital', 'Restaurant / Cafe',
    'Bank / ATM', 'Salon / Spa', 'Pharmacy', 'Any Commercial',
  ];
  String _retailWashrooms = 'Shared';
  static const List<String> _retailWashroomOptions = ['Private', 'Shared', 'None'];
  String _retailCustomerParking = 'Available';
  static const List<String> _retailParkingOptions = [
    'Available', 'Street Parking', 'Valet Parking', 'None',
  ];

  // --- Warehouse Specific Fields ---
  final TextEditingController _warehouseCeilingHeightCtrl = TextEditingController();
  bool _truckContainerAccess = true;
  final TextEditingController _warehouseLoadingDocksCtrl = TextEditingController();
  final TextEditingController _propertyLengthCtrl = TextEditingController();
  final TextEditingController _propertyWidthCtrl = TextEditingController();
  String _dimensionUnit = 'Feet';
  final TextEditingController _warehousePowerLoadCtrl = TextEditingController();
  String _warehouseFlooring = 'VDF / Trimix';

  // --- Commercial Land / Industrial Plot / Co-working Additions ---
  String _landUse = 'Commercial';
  static const List<String> _landUseOptions = ['Commercial', 'Industrial', 'Mixed Use'];
  String _roadAccess = 'Direct Access';
  static const List<String> _roadAccessOptions = ['Direct Access', 'Main Road', 'Service Road', 'Internal Road'];
  bool _powerAvailable = true;
  bool _waterAvailable = true;
  bool _wifiAvailable = true;
  bool _access24x7 = true;

  // --- Villa / Independent House Specific Fields ---
  String _villaFloorsConstructed = 'G+1 (2 Floors)';
  static const List<String> _villaFloorsOptions = [
    'Ground Floor Only', 'G+1 (2 Floors)', 'G+2 (3 Floors)', 'G+3 (4 Floors)',
  ];
  bool _hasPrivateGarden = false;
  bool _hasPrivateTerrace = true;
  String _carPorchCapacity = '2 Cars';
  static const List<String> _carPorchOptions = ['1 Car', '2 Cars', '3+ Cars', 'Open Space'];
  bool _hasServantRoom = false;

  // Documents (PDF & Image upload)
  final List<File> _documents = [];

  // Amenities (Category-specific enums)
  static const List<String> _plotAmenities = [
    'Boundary Wall',
    'Gated Colony',
    'Water Connection',
    'Electricity Meter',
    'Street Lights',
    'Park Facing',
    'Wide Road Access',
    'Sewage Line',
    'Rainwater Harvesting',
  ];

  static const List<String> _commercialOfficeAmenities = [
    'High Speed Elevators',
    '24/7 Power Backup',
    'Centralized AC',
    'Fire Safety Sprinklers',
    'Reserved Parking',
    'Visitor Parking',
    'CCTV & Security',
    'Reception Lobby',
    'Cafeteria / Pantry',
    'EV Charging',
  ];

  static const List<String> _commercialRetailAmenities = [
    'Main Road Facing',
    'High Footfall Area',
    'Corner Location',
    'Power Backup',
    '24/7 Security',
    'Loading / Unloading Bay',
    'Customer Parking',
    'Fire Extinguishers',
    'Water Storage',
  ];

  static const List<String> _warehouseAmenities = [
    'Heavy Vehicle / Truck Access',
    'High Power Load (3-Phase)',
    'Fire Hydrant & Sprinklers',
    'Loading Docks / Ramp',
    '24/7 Guard & CCTV',
    'Industrial Flooring',
    'Worker Washrooms',
    'Office Cabin Space',
    'Rainwater Harvesting',
  ];

  static const List<String> _villaAmenities = [
    'Private Garden',
    'Private Terrace',
    'Covered Car Porch',
    'Servant Quarters',
    'Gated Community',
    '24/7 Security & CCTV',
    '100% Power Backup',
    'Borewell / Water Supply',
    'Solar Water Heater',
  ];

  static const List<String> _residentialAmenities = [
    'Lift',
    'Power backup',
    'Security',
    'CCTV',
    'Gated community',
    'Gym',
    'Swimming pool',
    'Garden / Landscape',
    'Visitor parking',
    'EV charging',
  ];

  static List<String> get _commercialAmenities => [
    ..._commercialOfficeAmenities,
    ..._commercialRetailAmenities,
    ..._warehouseAmenities,
  ];

  List<String> get _currentDefaultAmenities {
    if (_isPlot) return _plotAmenities;
    if (_isCommercialOffice) return _commercialOfficeAmenities;
    if (_isCommercialRetail) return _commercialRetailAmenities;
    if (_isWarehouse) return _warehouseAmenities;
    if (_isVilla) return _villaAmenities;
    return _residentialAmenities;
  }

  final Set<String> _selectedAmenities = {};
  final TextEditingController _customAmenityCtrl = TextEditingController();

  // Indian States & UTs
  static const List<String> _indianStates = [
    'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Arunachal Pradesh', 'Assam',
    'Bihar', 'Chandigarh', 'Chhattisgarh', 'Dadra and Nagar Haveli and Daman and Diu',
    'Delhi', 'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jammu and Kashmir',
    'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Lakshadweep', 'Madhya Pradesh',
    'Maharashtra', 'Manipur', 'Meghalaya', 'Mizoram', 'Nagaland', 'Odisha',
    'Puducherry', 'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana',
    'Tripura', 'Uttar Pradesh', 'Uttarakhand', 'West Bengal'
  ];

  static const Map<String, List<String>> _stateCitiesMap = {
    'Andhra Pradesh': [
      'Visakhapatnam', 'Vijayawada', 'Guntur', 'Nellore', 'Kurnool', 'Rajahmundry',
      'Tirupati', 'Kakinada', 'Kadapa', 'Anantapur', 'Eluru', 'Vizianagaram', 'Machilipatnam', 'Ongole', 'Chittoor'
    ],
    'Arunachal Pradesh': ['Itanagar', 'Naharlagun', 'Pasighat', 'Tawang', 'Ziro'],
    'Assam': ['Guwahati', 'Silchar', 'Dibrugarh', 'Jorhat', 'Nagaon', 'Tinsukia', 'Tezpur', 'Bongaigaon'],
    'Bihar': [
      'Patna', 'Gaya', 'Bhagalpur', 'Muzaffarpur', 'Purnia', 'Darbhanga', 'Bihar Sharif', 'Arrah',
      'Begusarai', 'Katihar', 'Munger', 'Chhapra', 'Danapur', 'Bettiah', 'Saharsa', 'Sasaram',
      'Hajipur', 'Dehri', 'Siwan', 'Motihari', 'Nawada', 'Bagaha', 'Buxar', 'Kishanganj', 'Sitamarhi'
    ],
    'Chandigarh': ['Chandigarh'],
    'Chhattisgarh': ['Raipur', 'Bhilai', 'Bilaspur', 'Korba', 'Rajnandgaon', 'Durg', 'Jagdalpur', 'Ambikapur'],
    'Dadra and Nagar Haveli and Daman and Diu': ['Daman', 'Diu', 'Silvassa'],
    'Delhi': ['Delhi', 'New Delhi', 'North Delhi', 'South Delhi', 'East Delhi', 'West Delhi', 'Dwarka', 'Rohini', 'Connaught Place'],
    'Goa': ['Panaji', 'Margao', 'Vasco da Gama', 'Mapusa', 'Ponda'],
    'Gujarat': [
      'Ahmedabad', 'Surat', 'Vadodara', 'Rajkot', 'Bhavnagar', 'Jamnagar', 'Junagadh',
      'Gandhinagar', 'Anand', 'Navsari', 'Morbi', 'Nadiad', 'Surendranagar', 'Bharuch',
      'Mehsana', 'Bhuj', 'Porbandar', 'Valsad', 'Vapi'
    ],
    'Haryana': [
      'Ambala', 'Gurugram', 'Faridabad', 'Panipat', 'Karnal', 'Sonipat', 'Rohtak',
      'Hisar', 'Panchkula', 'Yamunanagar', 'Kurukshetra', 'Bahadurgarh', 'Rewari',
      'Palwal', 'Jind', 'Sirsa', 'Kaithal', 'Bhiwani'
    ],
    'Himachal Pradesh': ['Shimla', 'Dharamshala', 'Solan', 'Mandi', 'Kullu', 'Manali', 'Baddi', 'Bilaspur', 'Hamirpur', 'Una'],
    'Jammu and Kashmir': ['Srinagar', 'Jammu', 'Anantnag', 'Baramulla', 'Kathua', 'Udhampur', 'Sopore'],
    'Jharkhand': ['Ranchi', 'Jamshedpur', 'Dhanbad', 'Bokaro', 'Deoghar', 'Hazaribagh', 'Giridih', 'Ramgarh'],
    'Karnataka': [
      'Bengaluru', 'Mysuru', 'Hubballi', 'Dharwad', 'Mangaluru', 'Belagavi', 'Kalaburagi',
      'Davanagere', 'Ballari', 'Vijayapura', 'Shivamogga', 'Tumakuru', 'Udupi', 'Hassan', 'Bidar'
    ],
    'Kerala': ['Thiruvananthapuram', 'Kochi', 'Kozhikode', 'Kollam', 'Thrissur', 'Kannur', 'Alappuzha', 'Kottayam', 'Palakkad', 'Malappuram'],
    'Ladakh': ['Leh', 'Kargil'],
    'Lakshadweep': ['Kavaratti'],
    'Madhya Pradesh': [
      'Bhopal', 'Indore', 'Jabalpur', 'Gwalior', 'Ujjain', 'Sagar', 'Dewas', 'Satna',
      'Ratlam', 'Rewa', 'Murwara', 'Singrauli', 'Burhanpur', 'Khandwa', 'Morena', 'Bhind',
      'Chhindwara', 'Guna', 'Shivpuri', 'Vidisha', 'Damoh'
    ],
    'Maharashtra': [
      'Mumbai', 'Pune', 'Nagpur', 'Thane', 'Nashik', 'Kalyan-Dombivli', 'Vasai-Virar',
      'Chhatrapati Sambhaji Nagar', 'Navi Mumbai', 'Solapur', 'Mira-Bhayandar',
      'Bhiwandi', 'Amravati', 'Nanded', 'Kolhapur', 'Ulhasnagar', 'Sangli', 'Malegaon',
      'Jalgaon', 'Akola', 'Latur', 'Dhule', 'Ahmednagar', 'Chandrapur', 'Parbhani', 'Panvel'
    ],
    'Manipur': ['Imphal', 'Churachandpur', 'Thoubal'],
    'Meghalaya': ['Shillong', 'Tura', 'Jowai'],
    'Mizoram': ['Aizawl', 'Lunglei', 'Champhai'],
    'Nagaland': ['Kohima', 'Dimapur', 'Mokokchung'],
    'Odisha': ['Bhubaneswar', 'Cuttack', 'Rourkela', 'Berhampur', 'Sambalpur', 'Puri', 'Balasore', 'Bhadrak', 'Baripada', 'Jharsuguda'],
    'Puducherry': ['Puducherry', 'Karaikal', 'Mahe', 'Yanam'],
    'Punjab': [
      'Ludhiana', 'Amritsar', 'Jalandhar', 'Patiala', 'Bathinda', 'Mohali (SAS Nagar)',
      'Hoshiarpur', 'Batala', 'Pathankot', 'Moga', 'Abohar', 'Malerkotla', 'Khanna',
      'Phagwara', 'Kapurthala', 'Rajpura'
    ],
    'Rajasthan': [
      'Jaipur', 'Jodhpur', 'Kota', 'Bikaner', 'Ajmer', 'Udaipur', 'Bhilwara',
      'Alwar', 'Bharatpur', 'Sikar', 'Pali', 'Sri Ganganagar', 'Beawar', 'Kishangarh', 'Hanumangarh'
    ],
    'Sikkim': ['Gangtok', 'Namchi', 'Geyzing'],
    'Tamil Nadu': [
      'Chennai', 'Coimbatore', 'Madurai', 'Tiruchirappalli', 'Salem', 'Tiruppur',
      'Erode', 'Tirunelveli', 'Vellore', 'Thoothukudi', 'Dindigul', 'Thanjavur',
      'Ranipet', 'Nagercoil', 'Kanchipuram'
    ],
    'Telangana': ['Hyderabad', 'Warangal', 'Nizamabad', 'Khammam', 'Karimnagar', 'Ramagundam', 'Mahbubnagar', 'Nalgonda', 'Adilabad', 'Suryapet'],
    'Tripura': ['Agartala', 'Dharmanagar', 'Udaipur'],
    'Uttar Pradesh': [
      'Lucknow', 'Kanpur', 'Ghaziabad', 'Agra', 'Meerut', 'Varanasi', 'Prayagraj (Allahabad)',
      'Bareilly', 'Aligarh', 'Moradabad', 'Saharanpur', 'Gorakhpur', 'Noida', 'Greater Noida',
      'Firozabad', 'Jhansi', 'Muzaffarnagar', 'Mathura', 'Ayodhya', 'Rampur', 'Shahjahanpur',
      'Farrukhabad', 'Mau', 'Hapur', 'Etawah', 'Mirzapur', 'Bulandshahr', 'Sambhal', 'Amroha'
    ],
    'Uttarakhand': ['Dehradun', 'Haridwar', 'Roorkee', 'Haldwani', 'Rudrapur', 'Kashipur', 'Rishikesh', 'Nainital'],
    'West Bengal': ['Kolkata', 'Howrah', 'Asansol', 'Siliguri', 'Durgapur', 'Bardhaman', 'Malda', 'Baharampur', 'Habra', 'Kharagpur', 'Haldia'],
  };

  void _updateCityOptionsForState(String stateName) {
    final cleanState = stateName.toLowerCase().trim();
    final matchedKey = _stateCitiesMap.keys.firstWhere(
      (k) => k.toLowerCase() == cleanState,
      orElse: () => '',
    );
    if (matchedKey.isNotEmpty) {
      final cities = _stateCitiesMap[matchedKey] ?? [];
      _cityOptions.clear();
      _cityOptions.addAll(cities);
      if (!_cityOptions.contains(_city)) {
        _city = _cityOptions.isNotEmpty ? _cityOptions.first : '';
      }
    }
  }

  int _previewImageIndex = 0;

  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _reraCtrl = TextEditingController();
  bool _agreeTerms = true;
  Map<String, dynamic>? _createdProperty;

  // ==========================================================================
  // INIT & DISPOSE
  // ==========================================================================
  @override
  void initState() {
    super.initState();
    // Reuse the seller home controller (tag: sellerHome) when present so
    // opening Add Property does not create a second SellerController that
    // would reload the whole dashboard.
    if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
      _controller = Get.find<SellerController>(tag: 'sellerHome');
    } else if (Get.isRegistered<SellerController>()) {
      _controller = Get.find<SellerController>();
    } else {
      _controller = Get.put(SellerController());
    }

    // Initialize first default area row
    _areaRows.add(AreaDetailRow(unit: 'Sq. Ft.', type: 'Built-up Area', isPrimary: true));

    // Initialize furnishing quantities to 0
    for (final item in _furnishingItemsList) {
      _furnishingQuantities[item] = 0;
    }

    _localityCtrl.addListener(_onLocalityChanged);

    _resolveFlowRoleAndArguments();
    _checkForExistingDraft();
  }

  @override
  void dispose() {
    _localityCtrl.removeListener(_onLocalityChanged);
    _localityCtrl.dispose();
    _addressCtrl.dispose();
    _pincodeCtrl.dispose();
    _stateCtrl.dispose();
    _landmarkCtrl.dispose();
    _priceCtrl.dispose();
    _maintenanceCtrl.dispose();
    _customDepositCtrl.dispose();
    _totalFloorsCtrl.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _reraCtrl.dispose();
    _customAmenityCtrl.dispose();
    _plotFrontWidthCtrl.dispose();
    _plotDepthLengthCtrl.dispose();
    _plotRoadWidthCtrl.dispose();
    _officeWorkstationsCtrl.dispose();
    _officeCabinsCtrl.dispose();
    _retailFrontageCtrl.dispose();
    _warehouseCeilingHeightCtrl.dispose();
    _warehouseLoadingDocksCtrl.dispose();
    _propertyLengthCtrl.dispose();
    _propertyWidthCtrl.dispose();
    _warehousePowerLoadCtrl.dispose();
    for (final row in _areaRows) {
      row.dispose();
    }
    super.dispose();
  }

  void _onLocalityChanged() {
    final query = _localityCtrl.text.trim().toLowerCase();
    if (query.isEmpty) {
      if (_matchedLocalities.isNotEmpty) setState(() => _matchedLocalities = []);
      return;
    }
    final matches = _commonLocalitySuggestions
        .where((loc) => loc.toLowerCase().contains(query))
        .take(5)
        .toList();
    setState(() => _matchedLocalities = matches);
  }

  Future<void> _resolveFlowRoleAndArguments() async {
    final route = Get.currentRoute;
    if (route == AppRoutes.agentAddProperty) {
      if (mounted) setState(() => _isPartnerFlow = true);
    } else if (route == AppRoutes.addProperty) {
      if (mounted) setState(() => _isPartnerFlow = false);
    }

    try {
      final raw = await SecureStorageService.instance.getUserData();
      if (raw != null && raw.isNotEmpty) {
        final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
        final role = (map['role'] ?? map['accountType'] ?? '').toString().toLowerCase();
        if (mounted) {
          setState(() {
            _isPartnerFlow = (role == 'partner' || role == 'agent');
          });
        }
      }
    } catch (_) {}

    final args = Get.arguments;
    if (args is Map) {
      if (args['assignedPropertyId'] != null) {
        _assignedPropertyId = args['assignedPropertyId'].toString();
      }
      if (args['status'] == 'Active' || args['isEditing'] == true || args['isActive'] == true) {
        _isEditingActive = true;
      }
      if (args['title'] != null && args['title'].toString().isNotEmpty) {
        _titleCtrl.text = args['title'].toString();
      }
      if (args['city'] != null && args['city'].toString().isNotEmpty) {
        _city = args['city'].toString();
      }
      if (args['locality'] != null && args['locality'].toString().isNotEmpty) {
        _localityCtrl.text = args['locality'].toString();
      }
    }
  }

  // ==========================================================================
  // ACTIVE LISTING RESTRICTION RULE
  // ==========================================================================
  void _checkActiveEditRestriction(VoidCallback onAllowed) {
    if (_isEditingActive) {
      _showActiveListingRestrictionDialog();
    } else {
      onAllowed();
    }
  }

  void _showActiveListingRestrictionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Row(
          children: [
            Container(
              padding: EdgeInsets.all(6.r),
              decoration: BoxDecoration(color: Colors.amber.shade100, shape: BoxShape.circle),
              child: Icon(Icons.lock_rounded, color: Colors.amber.shade900, size: 20.sp),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                'Active Listing Rule',
                style: GoogleFonts.poppins(fontSize: 15.sp, fontWeight: FontWeight.w700, color: _navy),
              ),
            ),
          ],
        ),
        content: Text(
          'Listing Type and Building Type cannot be changed for an active listing.',
          style: GoogleFonts.poppins(fontSize: 12.5.sp, color: _navy.withValues(alpha: 0.85), height: 1.4),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: _border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            child: Text(
              'Continue Editing',
              style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _grey),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                _isEditingActive = false;
                _assignedPropertyId = null;
                _titleCtrl.clear();
                _priceCtrl.clear();
                _photos.clear();
                _video = null;
              });
              AppToast.showInfo('Started fresh new property listing.');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
            ),
            child: Text(
              'Add New Property',
              style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // COMPLETION PERCENTAGE CALCULATION
  // ==========================================================================
  int get _completionPercentage {
    int total = 10;
    int filled = 0;

    if (_listingType.isNotEmpty && _buildingType.isNotEmpty && _selectedPropertyType.isNotEmpty) filled++;
    if (_city.trim().isNotEmpty) filled++;
    if (_localityCtrl.text.trim().isNotEmpty) filled++;
    if (_addressCtrl.text.trim().isNotEmpty || _pincodeCtrl.text.trim().isNotEmpty) filled++;
    final p = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (p > 0) filled++;
    if (_areaRows.isNotEmpty && (double.tryParse(_areaRows.first.sizeCtrl.text.trim()) ?? 0) > 0) filled++;
    if (_isPlot || _selectedBhk.isNotEmpty) filled++;
    if (_isPlot || _furnishing.isNotEmpty) filled++;
    if (_photos.isNotEmpty) filled++;
    if (_listingType == 'Sale') {
      if (_possessionStatus.isNotEmpty && _ownershipType.isNotEmpty) filled++;
    } else {
      if (_securityDepositType.isNotEmpty) filled++;
    }

    return ((filled / total) * 100).round().clamp(0, 100);
  }

  // ==========================================================================
  // DRAFT PERSISTENCE
  // ==========================================================================
  Future<void> _saveDraft({bool showToast = false, bool navigateBackOnSave = false}) async {
    try {
      final draft = {
        'currentStep': _currentStep,
        'listingType': _listingType,
        'buildingType': _buildingType,
        'selectedPropertyType': _selectedPropertyType,
        'pgAvailableFor': _pgAvailableFor,
        'pgRoomType': _pgRoomType,
        'pgFoodCharges': _pgFoodCharges,
        'city': _city,
        'locality': _localityCtrl.text.trim(),
        'address': _addressCtrl.text.trim(),
        'pincode': _pincodeCtrl.text.trim(),
        'state': _stateCtrl.text.trim(),
        'landmark': _landmarkCtrl.text.trim(),
        'price': _priceCtrl.text.trim(),
        'priceBasis': _priceBasis,
        'priceUnit': _priceUnit,
        'priceAdvantages': _selectedPriceAdvantages.toList(),
        'rentalPaymentFrequency': _rentalPaymentFrequency,
        'maintenance': _maintenanceCtrl.text.trim(),
        'maintenanceBasis': _maintenanceBasis,
        'maintenanceIncludedInPrice': _maintenanceIncludedInPrice,
        'securityDepositType': _securityDepositType,
        'customDeposit': _customDepositCtrl.text.trim(),
        'possessionStatus': _possessionStatus,
        'saleTransactionType': _saleTransactionType,
        'ownershipType': _ownershipType,
        'availableFrom': _availableFrom,
        'availableDate': _availableDate?.toIso8601String(),
        'suitedFor': _selectedSuitedFor.toList(),
        'bhk': _selectedBhk,
        'bathrooms': _bathrooms,
        'balconies': _balconies,
        'floor': _floor,
        'totalFloors': _totalFloorsCtrl.text.trim(),
        'parking': _parking,
        'areaRows': _areaRows.map((r) => r.toJson()).toList(),
        'additionalSpaces': _selectedAdditionalSpaces.toList(),
        'amenities': _selectedAmenities.toList(),
        'furnishing': _furnishing,
        'furnishingQuantities': _furnishingQuantities,
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'reraNumber': _reraCtrl.text.trim(),

        // Category adaptive fields
        'plotFrontWidth': _plotFrontWidthCtrl.text.trim(),
        'plotDepthLength': _plotDepthLengthCtrl.text.trim(),
        'plotRoadWidth': _plotRoadWidthCtrl.text.trim(),
        'plotFacing': _plotFacing,
        'isCornerPlot': _isCornerPlot,
        'hasBoundaryWall': _hasBoundaryWall,
        'isGatedColony': _isGatedColony,
        'openSides': _openSides,
        'constructionAllowedFloors': _constructionAllowedFloors,

        'officeFitout': _officeFitout,
        'officeWorkstations': _officeWorkstationsCtrl.text.trim(),
        'officeCabins': _officeCabinsCtrl.text.trim(),
        'hasMeetingRooms': _hasMeetingRooms,
        'pantryType': _pantryType,
        'officeWashrooms': _officeWashrooms,

        'retailFrontage': _retailFrontageCtrl.text.trim(),
        'retailFloorLocation': _retailFloorLocation,
        'retailSuitableFor': _retailSuitableFor.toList(),
        'retailWashrooms': _retailWashrooms,
        'retailCustomerParking': _retailCustomerParking,

        'warehouseCeilingHeight': _warehouseCeilingHeightCtrl.text.trim(),
        'truckContainerAccess': _truckContainerAccess,
        'warehouseLoadingDocks': _warehouseLoadingDocksCtrl.text.trim(),
        'warehousePowerLoad': _warehousePowerLoadCtrl.text.trim(),
        'warehouseFlooring': _warehouseFlooring,
        'landUse': _landUse,
        'roadAccess': _roadAccess,
        'powerAvailable': _powerAvailable,
        'waterAvailable': _waterAvailable,
        'wifiAvailable': _wifiAvailable,
        'access24x7': _access24x7,

        'villaFloorsConstructed': _villaFloorsConstructed,
        'hasPrivateGarden': _hasPrivateGarden,
        'hasPrivateTerrace': _hasPrivateTerrace,
        'carPorchCapacity': _carPorchCapacity,
        'hasServantRoom': _hasServantRoom,
      };
      await StorageService.instance.savePropertyDraft(draft);
      if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
        Get.find<SellerController>(tag: 'sellerHome').localDraft.value = draft;
      }
      if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
        Get.find<SellerController>(tag: 'myPropertiesScreen').localDraft.value = draft;
      }
      if (Get.isRegistered<SellerController>()) {
        Get.find<SellerController>().localDraft.value = draft;
      }
      if (Get.isRegistered<PartnerHomeController>()) {
        Get.find<PartnerHomeController>().localDraft.value = draft;
      }
      if (showToast && mounted) {
        AppToast.showSuccess('Property draft saved successfully.');
        if (navigateBackOnSave) {
          // Let the user see the toast before the screen closes.
          await Future.delayed(const Duration(milliseconds: 700));
          if (mounted) Get.back();
        }
      } else if (navigateBackOnSave && mounted) {
        Get.back();
      }
    } catch (_) {}
  }

  bool _hasAnyDraftData() {
    return _currentStep > 0 ||
        _localityCtrl.text.trim().isNotEmpty ||
        _priceCtrl.text.trim().isNotEmpty ||
        _titleCtrl.text.trim().isNotEmpty ||
        _addressCtrl.text.trim().isNotEmpty ||
        _photos.isNotEmpty;
  }

  Future<void> _checkForExistingDraft() async {
    final draft = await StorageService.instance.getPropertyDraft();
    if (draft == null || !mounted) return;

    final title = (draft['title'] ?? '').toString();
    Get.bottomSheet(
      Material(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        clipBehavior: Clip.antiAlias,
        child: Container(
          padding: EdgeInsets.all(20.r),
          child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: const BoxDecoration(color: _greenLight, shape: BoxShape.circle),
                    child: Icon(Icons.restore_page_rounded, color: _green, size: 24.sp),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Restore Saved Draft?',
                            style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w700, color: _navy)),
                        Text(
                          title.isNotEmpty
                              ? 'Resume "$title"'
                              : 'You have an unsaved draft from your previous session.',
                          style: GoogleFonts.poppins(fontSize: 11.sp, color: _grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 18.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await StorageService.instance.clearPropertyDraft();
                        Get.back();
                        if (mounted) AppToast.showInfo('Draft discarded.');
                      },
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _border),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: Text('Discard',
                          style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _grey)),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        _restoreDraft(draft);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: Text('Resume Draft',
                          style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    isDismissible: true,
  );
}

  void _restoreDraft(Map<String, dynamic> draft) {
    setState(() {
      _currentStep = (draft['currentStep'] as int? ?? 0).clamp(0, _totalSteps - 1);
      _listingType = draft['listingType']?.toString() ?? 'Sale';
      _buildingType = draft['buildingType']?.toString() ?? 'Residential';
      _selectedPropertyType = draft['selectedPropertyType']?.toString() ?? 'Apartment';
      _pgAvailableFor = draft['pgAvailableFor']?.toString() ?? 'All';
      _pgRoomType = draft['pgRoomType']?.toString() ?? 'Private Room';
      _pgFoodCharges = draft['pgFoodCharges']?.toString() ?? 'No';

      _city = draft['city']?.toString() ?? _city;
      _localityCtrl.text = draft['locality']?.toString() ?? '';
      _addressCtrl.text = draft['address']?.toString() ?? '';
      _pincodeCtrl.text = draft['pincode']?.toString() ?? '';
      _stateCtrl.text = draft['state']?.toString() ?? '';
      _landmarkCtrl.text = draft['landmark']?.toString() ?? '';

      _priceCtrl.text = draft['price']?.toString() ?? '';
      _priceBasis = draft['priceBasis']?.toString() ?? 'All Inclusive';
      _priceUnit = draft['priceUnit']?.toString() ?? '₹';
      if (draft['priceAdvantages'] is List) {
        _selectedPriceAdvantages.clear();
        _selectedPriceAdvantages.addAll(List<String>.from(draft['priceAdvantages'] as List));
      }

      _rentalPaymentFrequency = draft['rentalPaymentFrequency']?.toString() ?? 'Per Month';
      _maintenanceCtrl.text = draft['maintenance']?.toString() ?? '';
      _maintenanceBasis = draft['maintenanceBasis']?.toString() ?? 'Per Sq. Ft.';
      _maintenanceIncludedInPrice = draft['maintenanceIncludedInPrice'] as bool? ?? false;
      _securityDepositType = draft['securityDepositType']?.toString() ?? 'Zero Deposit';
      _customDepositCtrl.text = draft['customDeposit']?.toString() ?? '';

      _possessionStatus = draft['possessionStatus']?.toString() ?? 'Ready to Move';
      _saleTransactionType = draft['saleTransactionType']?.toString() ?? 'Resale';
      _ownershipType = draft['ownershipType']?.toString() ?? 'Free Hold';
      _availableFrom = draft['availableFrom']?.toString() ?? 'Immediately';
      if (draft['availableDate'] != null) {
        _availableDate = DateTime.tryParse(draft['availableDate'].toString());
      }
      if (draft['suitedFor'] is List) {
        _selectedSuitedFor.clear();
        _selectedSuitedFor.addAll(List<String>.from(draft['suitedFor'] as List));
      }

      _selectedBhk = draft['bhk']?.toString() ?? '2 BHK';
      _bathrooms = draft['bathrooms']?.toString() ?? '2';
      _balconies = draft['balconies']?.toString() ?? '1';
      _floor = draft['floor']?.toString() ?? '1';
      _totalFloorsCtrl.text = draft['totalFloors']?.toString() ?? '';

      if (draft['additionalSpaces'] is List) {
        _selectedAdditionalSpaces.clear();
        _selectedAdditionalSpaces.addAll(List<String>.from(draft['additionalSpaces'] as List));
      }
      if (draft['amenities'] is List) {
        _selectedAmenities.clear();
        _selectedAmenities.addAll(List<String>.from(draft['amenities'] as List));
      }
      _furnishing = draft['furnishing']?.toString() ?? 'Semi-Furnished';
      if (draft['furnishingQuantities'] is Map) {
        final fMap = draft['furnishingQuantities'] as Map;
        fMap.forEach((k, v) {
          _furnishingQuantities[k.toString()] = int.tryParse(v.toString()) ?? 0;
        });
      }

      _titleCtrl.text = draft['title']?.toString() ?? '';
      _descCtrl.text = draft['description']?.toString() ?? '';
      _reraCtrl.text = draft['reraNumber']?.toString() ?? '';

      // Category adaptive fields
      _plotFrontWidthCtrl.text = draft['plotFrontWidth']?.toString() ?? '';
      _plotDepthLengthCtrl.text = draft['plotDepthLength']?.toString() ?? '';
      _plotRoadWidthCtrl.text = draft['plotRoadWidth']?.toString() ?? '';
      _plotFacing = draft['plotFacing']?.toString() ?? 'East';
      _isCornerPlot = draft['isCornerPlot'] as bool? ?? false;
      _hasBoundaryWall = draft['hasBoundaryWall'] as bool? ?? false;
      _isGatedColony = draft['isGatedColony'] as bool? ?? false;
      _openSides = draft['openSides']?.toString() ?? '1';
      _constructionAllowedFloors = draft['constructionAllowedFloors']?.toString() ?? '3 Floors';

      _officeFitout = draft['officeFitout']?.toString() ?? 'Fully Furnished';
      _officeWorkstationsCtrl.text = draft['officeWorkstations']?.toString() ?? '';
      _officeCabinsCtrl.text = draft['officeCabins']?.toString() ?? '';
      _hasMeetingRooms = draft['hasMeetingRooms'] as bool? ?? true;
      _pantryType = draft['pantryType']?.toString() ?? 'Dry';
      _officeWashrooms = draft['officeWashrooms']?.toString() ?? 'Private';

      _retailFrontageCtrl.text = draft['retailFrontage']?.toString() ?? '';
      _retailFloorLocation = draft['retailFloorLocation']?.toString() ?? 'Ground Floor';
      if (draft['retailSuitableFor'] is List) {
        _retailSuitableFor.clear();
        _retailSuitableFor.addAll(List<String>.from(draft['retailSuitableFor'] as List));
      }
      _retailWashrooms = draft['retailWashrooms']?.toString() ?? 'Shared';
      _retailCustomerParking = draft['retailCustomerParking']?.toString() ?? 'Available';

      _warehouseCeilingHeightCtrl.text = draft['warehouseCeilingHeight']?.toString() ?? '';
      _truckContainerAccess = draft['truckContainerAccess'] as bool? ?? true;
      _warehouseLoadingDocksCtrl.text = draft['warehouseLoadingDocks']?.toString() ?? '';
      _warehousePowerLoadCtrl.text = draft['warehousePowerLoad']?.toString() ?? '';
      _warehouseFlooring = draft['warehouseFlooring']?.toString() ?? 'VDF / Trimix';

      _parking = draft['parking']?.toString() ?? '1';
      _landUse = draft['landUse']?.toString() ?? 'Commercial';
      _roadAccess = draft['roadAccess']?.toString() ?? 'Direct Access';
      _powerAvailable = draft['powerAvailable'] as bool? ?? true;
      _waterAvailable = draft['waterAvailable'] as bool? ?? true;
      _wifiAvailable = draft['wifiAvailable'] as bool? ?? true;
      _access24x7 = draft['access24x7'] as bool? ?? true;
      _villaFloorsConstructed = draft['villaFloorsConstructed']?.toString() ?? 'G+1 (2 Floors)';
      _hasPrivateGarden = draft['hasPrivateGarden'] as bool? ?? false;
      _hasPrivateTerrace = draft['hasPrivateTerrace'] as bool? ?? true;
      _carPorchCapacity = draft['carPorchCapacity']?.toString() ?? '2 Cars';
      _hasServantRoom = draft['hasServantRoom'] as bool? ?? false;
    });
    AppToast.showSuccess('Draft restored successfully!');
  }

  // ==========================================================================
  // NAVIGATION & SUBMIT
  // ==========================================================================
  void _onNext() {
    FocusScope.of(context).unfocus();
    switch (_currentStep) {
      case 0:
        if (_selectedPropertyType.isEmpty) {
          AppToast.showError('Please select a property type.');
          return;
        }
        break;
      case 1:
        if (_city.trim().isEmpty) {
          AppToast.showError('Please select or enter the property city.');
          return;
        }
        if (_localityCtrl.text.trim().isEmpty) {
          AppToast.showError('Please enter locality / society.');
          return;
        }
        break;
      case 2:
        final p = double.tryParse(_priceCtrl.text.trim()) ?? 0;
        if (p <= 0) {
          AppToast.showError(_listingType == 'Sale' ? 'Please enter a valid property price.' : 'Please enter rent amount.');
          return;
        }
        if (_listingType == 'Rent' && _securityDepositType == 'Other') {
          final cd = double.tryParse(_customDepositCtrl.text.trim()) ?? 0;
          if (cd <= 0) {
            AppToast.showError('Please enter custom security deposit amount.');
            return;
          }
        }
        if (_listingType == 'Rent' && _availableFrom == 'Later' && _availableDate == null) {
          AppToast.showError('Please select the availability date.');
          return;
        }
        break;
      case 3:
        if (!_isPlot && _selectedBhk.isEmpty) {
          AppToast.showError('Please choose BHK configuration.');
          return;
        }
        if (_areaRows.isEmpty || (double.tryParse(_areaRows.first.sizeCtrl.text.trim()) ?? 0) <= 0) {
          AppToast.showError('Please enter valid area size.');
          return;
        }
        break;
      case 4:
        if (_photos.isEmpty) {
          AppToast.showError('Minimum one property image is required.');
          return;
        }
        // Document upload is optional - listing allowed without documents
        break;
    }

    _saveDraft(showToast: false);
    setState(() => _currentStep++);
  }

  Future<void> _submitListing() async {
    if (_photos.isEmpty) {
      AppToast.showError('At least one property image is required before submitting.');
      return;
    }
    // Document upload is optional - listing allowed without documents
    if (!_agreeTerms) {
      AppToast.showWarning('Please accept the Terms & Conditions to submit listing.');
      return;
    }

    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0.0;
    final primaryAreaRow = _areaRows.firstWhere((r) => r.isPrimary, orElse: () => _areaRows.first);
    final areaVal = double.tryParse(primaryAreaRow.sizeCtrl.text.trim()) ?? 0.0;

    // Compile furnishing items summary
    final activeFurnishings = <String>[];
    final structuredFurnishingItems = <Map<String, dynamic>>[];
    _furnishingQuantities.forEach((item, qty) {
      if (qty > 0) {
        activeFurnishings.add('$item ($qty)');
        structuredFurnishingItems.add({'name': item.trim(), 'quantity': qty});
      }
    });
    for (final c in _customFurnishingItems) {
      if (c.quantity > 0) {
        activeFurnishings.add('${c.name} (${c.quantity})');
        structuredFurnishingItems.add({'name': c.name.trim(), 'quantity': c.quantity});
      }
    }

    final autoTitle = _titleCtrl.text.trim().isNotEmpty
        ? _titleCtrl.text.trim()
        : (_isApartment || _isVilla
            ? '$_selectedBhk $_selectedPropertyType for $_listingType in ${_localityCtrl.text.trim()}, $_city'
            : '$_selectedPropertyType for $_listingType in ${_localityCtrl.text.trim()}, $_city');

    final fields = <String, dynamic>{
      'title': autoTitle,
      'transactionType': _listingType,
      'purpose': _listingType,
      'category': _buildingType,
      'propertyCategory': _buildingType,
      'propertyType': _selectedPropertyType,
      'status': 'Submitted',
      'price': price,
      'priceBasis': _priceBasis,
      if (_selectedPriceAdvantages.isNotEmpty) 'priceAdvantages': _selectedPriceAdvantages.join(', '),
      if (_listingType == 'Rent') ...{
        'rent': price,
        'rentalPaymentFrequency': _rentalPaymentFrequency,
        'maintenance': double.tryParse(_maintenanceCtrl.text.trim()) ?? 0,
        'maintenanceBasis': _maintenanceBasis,
        'maintenanceIncluded': _maintenanceIncludedInPrice,
        'securityDepositType': _securityDepositType,
        'securityDeposit': _calculateSecurityDeposit(),
        'availableFrom': _availableFrom,
        if (_availableDate != null) 'availableDate': _availableDate!.toIso8601String(),
        if (_selectedSuitedFor.isNotEmpty) 'suitedFor': _selectedSuitedFor.join(', '),
      },
      if (_isPG) ...{
        'availableFor': _pgAvailableFor,
        'roomType': _pgRoomType,
        'foodChargesIncluded': _pgFoodCharges == 'Yes',
      },
      'city': _city,
      'locality': _localityCtrl.text.trim(),
      'societyName': _localityCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'pinCode': _pincodeCtrl.text.trim(),
      if (_stateCtrl.text.trim().isNotEmpty) 'state': _stateCtrl.text.trim(),
      if (_landmarkCtrl.text.trim().isNotEmpty) 'landmark': _landmarkCtrl.text.trim(),
      if (_latitude != null) 'latitude': _latitude,
      if (_longitude != null) 'longitude': _longitude,
      'propertySize': areaVal,
      'sizeUnit': primaryAreaRow.unit == 'Sq. Yd.' ? 'sqyd' : (primaryAreaRow.unit == 'Sq. M.' ? 'sqm' : 'sqft'),
      'areaType': primaryAreaRow.type,
      'areaDetails': _areaRows
          .map((r) => {
                'value': double.tryParse(r.sizeCtrl.text.trim()) ?? 0,
                'type': r.type,
                'unit': r.unit,
                'display': r.isPrimary,
              })
          .where((e) => (e['value'] as num) > 0)
          .toList(),
      'superBuiltupArea': () {
        final builtRow = _areaRows.where((r) => r.type.toLowerCase().contains('built'));
        if (builtRow.isNotEmpty) {
          final v = double.tryParse(builtRow.first.sizeCtrl.text.trim());
          if (v != null && v > 0) return v;
        }
        return areaVal;
      }(),
      'carpetArea': () {
        final carpRow = _areaRows.where((r) => r.type.toLowerCase().contains('carpet'));
        if (carpRow.isNotEmpty) {
          final v = double.tryParse(carpRow.first.sizeCtrl.text.trim());
          if (v != null && v > 0) return v;
        }
        return areaVal;
      }(),
      'propertyLength': double.tryParse(_propertyLengthCtrl.text.trim()),
      'propertyWidth': double.tryParse(_propertyWidthCtrl.text.trim()),
      'dimensionUnit': _dimensionUnit,
      'facing': _plotFacing,
      if (_isPlot) ...{
        'plotFrontWidth': _plotFrontWidthCtrl.text.trim(),
        'plotDepthLength': _plotDepthLengthCtrl.text.trim(),
        if (_plotFrontWidthCtrl.text.trim().isNotEmpty && _plotDepthLengthCtrl.text.trim().isNotEmpty)
          'plotDimensions': '${_plotFrontWidthCtrl.text.trim()} x ${_plotDepthLengthCtrl.text.trim()} ft',
        'roadWidth': _plotRoadWidthCtrl.text.trim(),
        'isCornerPlot': _isCornerPlot,
        'hasBoundaryWall': _hasBoundaryWall,
        'isGatedColony': _isGatedColony,
        'openSides': _openSides,
        'constructionAllowed': _constructionAllowedFloors,
        if (_buildingType == 'Commercial') ...{
          'landUse': _landUse,
          'permittedLandUse': _isIndustrialPlot ? 'Industrial' : _landUse,
          'roadAccess': _roadAccess,
        },
        if (_isIndustrialPlot) ...{
          'powerAvailable': _powerAvailable,
          'waterAvailable': _waterAvailable,
        },
      },
      if (_isCommercialOffice) ...{
        'fitoutStatus': _officeFitout,
        'workstations': _officeWorkstationsCtrl.text.trim(),
        'cabins': _officeCabinsCtrl.text.trim(),
        'meetingRooms': _hasMeetingRooms,
        'pantryType': _pantryType,
        'washroomType': _officeWashrooms,
        'floor': _floor,
        if (_totalFloorsCtrl.text.trim().isNotEmpty) 'totalFloors': _totalFloorsCtrl.text.trim(),
        'parking': _parking,
        if (_selectedPropertyType.toLowerCase().contains('co-working') ||
            _selectedPropertyType.toLowerCase().contains('coworking')) ...{
          'internet': _wifiAvailable ? 'High-speed Wi-Fi' : '',
          'access24x7': _access24x7,
        },
      },
      if (_isCommercialRetail) ...{
        'frontage': _retailFrontageCtrl.text.trim(),
        'floor': _retailFloorLocation,
        if (_plotRoadWidthCtrl.text.trim().isNotEmpty) 'roadWidth': _plotRoadWidthCtrl.text.trim(),
        if (_selectedPropertyType.toLowerCase().contains('showroom') &&
            _warehouseCeilingHeightCtrl.text.trim().isNotEmpty)
          'ceilingHeight': _warehouseCeilingHeightCtrl.text.trim(),
        'suitableFor': _retailSuitableFor.join(', '),
        'washroomType': _retailWashrooms,
        'customerParking': _retailCustomerParking,
        'furnishing': _furnishing,
      },
      if (_isWarehouse) ...{
        'ceilingHeight': _warehouseCeilingHeightCtrl.text.trim(),
        'truckAccess': _truckContainerAccess,
        'loadingDocks': _warehouseLoadingDocksCtrl.text.trim(),
        'powerLoad': _warehousePowerLoadCtrl.text.trim(),
        'flooringType': _warehouseFlooring,
      },
      if (_isVilla) ...{
        'bhk': _selectedBhk,
        'bedrooms': _selectedBhk.replaceAll(RegExp(r'[^0-9]'), '').isEmpty ? '1' : _selectedBhk.replaceAll(RegExp(r'[^0-9]'), ''),
        'bathrooms': _bathrooms,
        'balconies': _balconies,
        'totalFloors': _villaFloorsConstructed,
        'privateGarden': _hasPrivateGarden,
        'privateTerrace': _hasPrivateTerrace,
        'carPorch': _carPorchCapacity,
        'parking': _carPorchCapacity,
        'servantRoom': _hasServantRoom,
        'furnishing': _furnishing,
        if (structuredFurnishingItems.isNotEmpty) 'furnishingItems': structuredFurnishingItems,
        if (activeFurnishings.isNotEmpty) 'furnishingInventory': activeFurnishings.join(', '),
        if (_selectedAdditionalSpaces.isNotEmpty) 'additionalSpaces': _selectedAdditionalSpaces.join(', '),
      },
      if (_isApartment) ...{
        'bhk': _selectedBhk,
        'bedrooms': _selectedBhk.replaceAll(RegExp(r'[^0-9]'), '').isEmpty ? '1' : _selectedBhk.replaceAll(RegExp(r'[^0-9]'), ''),
        'bathrooms': _bathrooms,
        'balconies': _balconies,
        'floor': _floor,
        if (_totalFloorsCtrl.text.trim().isNotEmpty) 'totalFloors': _totalFloorsCtrl.text.trim(),
        'parking': _parking,
        'privateTerrace': _selectedAdditionalSpaces.any((s) => s.toLowerCase().contains('terrace')),
        'furnishing': _furnishing,
        if (structuredFurnishingItems.isNotEmpty) 'furnishingItems': structuredFurnishingItems,
        if (activeFurnishings.isNotEmpty) 'furnishingInventory': activeFurnishings.join(', '),
        if (_selectedAdditionalSpaces.isNotEmpty) 'additionalSpaces': _selectedAdditionalSpaces.join(', '),
      },
      if (_buildingType != 'Residential' && _selectedAmenities.isNotEmpty) 'amenities': _selectedAmenities.toList(),
      if (_listingType == 'Sale') ...{
        'possessionStatus': _possessionStatus,
        'saleTransactionType': _saleTransactionType,
        'ownershipTitle': _ownershipType,
      },
      'description': _descCtrl.text.trim().isNotEmpty ? _descCtrl.text.trim() : autoTitle,
      if (_reraCtrl.text.trim().isNotEmpty) 'reraNumber': _reraCtrl.text.trim(),
      if (_assignedPropertyId != null) 'assignedPropertyId': _assignedPropertyId,
      if (_isPartnerFlow) 'isPartnerFlow': true,
    };

    final result = await _controller.submitNewProperty(
      fields: fields,
      images: _photos,
      video: _video,
      documents: _documents,
    );

    if (!mounted) return;

    if (result != null) {
      await StorageService.instance.clearPropertyDraft();
      if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
        Get.find<SellerController>(tag: 'sellerHome').localDraft.value = null;
      }
      if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
        Get.find<SellerController>(tag: 'myPropertiesScreen').localDraft.value = null;
      }
      if (Get.isRegistered<SellerController>()) {
        Get.find<SellerController>().localDraft.value = null;
      }
      if (Get.isRegistered<PartnerHomeController>()) {
        Get.find<PartnerHomeController>().localDraft.value = null;
      }

      if (_isPartnerFlow) {
        if (Get.isRegistered<PartnerHomeController>()) {
          Get.find<PartnerHomeController>().loadProperties();
        }
      } else {
        if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
          Get.find<SellerController>(tag: 'sellerHome').loadSellerHome(silent: true);
        }
        if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
          Get.find<SellerController>(tag: 'myPropertiesScreen').loadSellerHome(silent: true);
        }
      }

      setState(() {
        _createdProperty = result;
        _currentStep = _totalSteps;
      });

      AppToast.showSuccess('Property listing submitted successfully!');
    } else {
      final err = _controller.submitPropertyError.value;
      AppToast.showError(err.isNotEmpty ? err : 'Submission failed. Please check your connection and try again.');
    }
  }

  double _calculateSecurityDeposit() {
    final rent = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    if (_securityDepositType == 'Zero Deposit') return 0;
    if (_securityDepositType == 'One Month') return rent;
    if (_securityDepositType == 'Two Months') return rent * 2;
    return double.tryParse(_customDepositCtrl.text.trim()) ?? 0;
  }

  void _navigateToProperties() {
    if (_isPartnerFlow) {
      if (Get.isRegistered<PartnerHomeController>()) {
        final ph = Get.find<PartnerHomeController>();
        ph.propertiesTab.value = 'In Review';
        if (_createdProperty != null) {
          final propMap = Map<String, dynamic>.from(_createdProperty!);
          propMap['status'] = 'In Review';
          ph.addOrUpdateLocalProperty(propMap);
        }
        ph.loadProperties();
        ph.goToTab(2);
      }
      Get.offAllNamed(AppRoutes.partnerDashboard);
    } else {
      if (Get.isRegistered<SellerController>(tag: 'sellerHome')) {
        Get.find<SellerController>(tag: 'sellerHome').loadSellerHome(silent: true);
      }
      if (Get.isRegistered<SellerController>(tag: 'myPropertiesScreen')) {
        Get.find<SellerController>(tag: 'myPropertiesScreen').loadSellerHome(silent: true);
      }
      Get.offAllNamed(AppRoutes.sellerHome, arguments: {'tab': 1});
    }
  }

  final Geocoding _geocoding = Geocoding();

  // ==========================================================================
  // GEOCODING PINCODE & MAP PICKER HELPERS
  // ==========================================================================
  Future<Map<String, dynamic>?> _fetchPostalPincodeData(String pin) async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
      final req = await client.getUrl(Uri.parse('https://api.postalpincode.in/pincode/$pin'));
      final res = await req.close();
      if (res.statusCode == 200) {
        final text = await res.transform(utf8.decoder).join();
        final jsonList = jsonDecode(text);
        if (jsonList is List && jsonList.isNotEmpty) {
          final first = jsonList.first;
          if (first is Map && first['Status'] == 'Success') {
            final poList = first['PostOffice'];
            if (poList is List && poList.isNotEmpty) {
              final po = poList.first as Map<String, dynamic>;
              final names = poList
                  .map((e) => (e['Name'] ?? '').toString().trim())
                  .where((s) => s.isNotEmpty)
                  .toList();
              return {
                'state': (po['State'] ?? '').toString().trim(),
                'district': (po['District'] ?? '').toString().trim(),
                'locality': (po['Name'] ?? '').toString().trim(),
                'localities': names,
              };
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  Future<void> _geocodePincode(String pin) async {
    final cleanPin = pin.trim();
    if (cleanPin.length != 6) return;
    setState(() => _isGeocoding = true);
    try {
      // 1. Fetch exact Indian postal records (District/City, State, Localities)
      final postalData = await _fetchPostalPincodeData(cleanPin);
      String? resolvedState = postalData?['state'];
      String? resolvedCity = postalData?['district'];
      String? resolvedLocality = postalData?['locality'];
      List<String> localities = (postalData?['localities'] as List<String>?) ?? [];

      // 2. Fetch coordinates via Geocoding
      double? lat;
      double? lng;
      try {
        final query = resolvedCity != null && resolvedState != null
            ? '$cleanPin, $resolvedCity, $resolvedState, India'
            : '$cleanPin, India';
        final locs = await _geocoding.locationFromAddress(query);
        if (locs.isNotEmpty) {
          lat = locs.first.latitude;
          lng = locs.first.longitude;
        }
      } catch (_) {}

      // 3. Fallback placemark geocode if postal data was unavailable
      if (lat != null && lng != null && (resolvedState == null || resolvedCity == null)) {
        try {
          final marks = await _geocoding.placemarkFromCoordinates(lat, lng);
          if (marks.isNotEmpty) {
            final p = marks.first;
            resolvedState ??= p.administrativeArea;
            resolvedCity ??= p.locality ?? p.subAdministrativeArea;
            resolvedLocality ??= p.subLocality ?? p.locality;
          }
        } catch (_) {}
      }

      if (mounted) {
        setState(() {
          if (lat != null) _latitude = lat;
          if (lng != null) _longitude = lng;

          if (resolvedState != null && resolvedState.isNotEmpty) {
            _stateCtrl.text = resolvedState;
            _updateCityOptionsForState(resolvedState);
          }
          if (resolvedCity != null && resolvedCity.isNotEmpty) {
            if (!_cityOptions.contains(resolvedCity)) {
              _cityOptions.insert(0, resolvedCity);
            }
            _city = resolvedCity;
          }
          if (localities.isNotEmpty) {
            _matchedLocalities = localities;
          }
          if (resolvedLocality != null && resolvedLocality.isNotEmpty) {
            _localityCtrl.text = resolvedLocality;
          }
          // Do NOT auto-fill _addressCtrl.text; let user enter their exact street address manually
        });
        AppToast.showSuccess('Auto-filled State (${resolvedState ?? ''}), City (${resolvedCity ?? ''}) & Locality from PIN Code!');
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _isGeocoding = false);
    }
  }

  Future<void> _fetchCurrentLocation() async {
    setState(() => _isFetchingCurrentLocation = true);
    try {
      final loc = await Get.find<LocationService>().getCurrentLocation();
      _latitude = loc.latitude;
      _longitude = loc.longitude;

      String state = loc.state;
      String city = loc.city;
      String pincode = loc.pinCode;
      String locality = '';

      // Detailed placemarks from coordinates
      try {
        final marks = await _geocoding.placemarkFromCoordinates(loc.latitude, loc.longitude);
        if (marks.isNotEmpty) {
          final p = marks.first;
          if (p.administrativeArea?.isNotEmpty == true) state = p.administrativeArea!;
          final cName = p.locality?.isNotEmpty == true
              ? p.locality!
              : (p.subAdministrativeArea?.isNotEmpty == true ? p.subAdministrativeArea! : null);
          if (cName != null) city = cName;
          if (p.postalCode?.isNotEmpty == true) pincode = p.postalCode!;
          if (p.subLocality?.isNotEmpty == true) {
            locality = p.subLocality!;
          } else if (p.locality?.isNotEmpty == true) {
            locality = p.locality!;
          }
        }
      } catch (_) {}

      // If pincode found, enrich with postal data too
      if (pincode.length == 6) {
        final postal = await _fetchPostalPincodeData(pincode);
        if (postal != null) {
          if (state.isEmpty && postal['state'] != null) state = postal['state']!;
          if (city.isEmpty && postal['district'] != null) city = postal['district']!;
          if (locality.isEmpty && postal['locality'] != null) locality = postal['locality']!;
          if (postal['localities'] is List<String>) {
            _matchedLocalities = postal['localities'] as List<String>;
          }
        }
      }

      if (mounted) {
        setState(() {
          if (state.isNotEmpty) {
            _stateCtrl.text = state;
            _updateCityOptionsForState(state);
          }
          if (city.isNotEmpty) {
            if (!_cityOptions.contains(city)) {
              _cityOptions.insert(0, city);
            }
            _city = city;
          }
          if (locality.isNotEmpty) _localityCtrl.text = locality;
          if (pincode.isNotEmpty) _pincodeCtrl.text = pincode;
          // Do NOT auto-fill _addressCtrl.text; let user enter their exact street address manually
        });
        AppToast.showSuccess('Current location fetched! Enter your street address.');
      }
    } catch (e) {
      if (mounted) {
        AppToast.showError('Could not fetch location: $e');
      }
    } finally {
      if (mounted) setState(() => _isFetchingCurrentLocation = false);
    }
  }

  Future<void> _pickOnMap() async {
    final LatLng? picked = await Get.to<LatLng>(() => MapPickerScreen(
          initial: _latitude != null && _longitude != null
              ? LatLng(_latitude!, _longitude!)
              : const LatLng(30.3753, 76.7821),
        ));
    if (picked != null) {
      setState(() {
        _latitude = picked.latitude;
        _longitude = picked.longitude;
        _isGeocoding = true;
      });
      AppToast.showSuccess('Map pin selected. Auto-filling address...');
      try {
        final marks = await _geocoding.placemarkFromCoordinates(picked.latitude, picked.longitude);
        if (marks.isNotEmpty && mounted) {
          final p = marks.first;
          String state = p.administrativeArea ?? '';
          String? city = p.locality?.isNotEmpty == true
              ? p.locality!
              : (p.subAdministrativeArea?.isNotEmpty == true ? p.subAdministrativeArea! : null);
          String locality = p.subLocality?.isNotEmpty == true
              ? p.subLocality!
              : (p.locality?.isNotEmpty == true ? p.locality! : '');
          String pincode = p.postalCode ?? '';

          // If pincode present, also enrich with postal API
          if (pincode.length == 6) {
            final postal = await _fetchPostalPincodeData(pincode);
            if (postal != null) {
              if (state.isEmpty && postal['state'] != null) state = postal['state']!;
              if ((city == null || city.isEmpty) && postal['district'] != null) city = postal['district']!;
              if (locality.isEmpty && postal['locality'] != null) locality = postal['locality']!;
              if (postal['localities'] is List<String>) {
                _matchedLocalities = postal['localities'] as List<String>;
              }
            }
          }

          setState(() {
            if (pincode.isNotEmpty) _pincodeCtrl.text = pincode;
            if (state.isNotEmpty) {
              _stateCtrl.text = state;
              _updateCityOptionsForState(state);
            }
            if (city != null && city.isNotEmpty) {
              if (!_cityOptions.contains(city)) {
                _cityOptions.insert(0, city);
              }
              _city = city;
            }
            if (locality.isNotEmpty) _localityCtrl.text = locality;
            // Do NOT auto-fill _addressCtrl.text; let user enter their exact street address manually
          });
          AppToast.showSuccess('State, City, Locality & Pincode auto-filled from Map!');
        }
      } catch (_) {
      } finally {
        if (mounted) setState(() => _isGeocoding = false);
      }
    }
  }

  void _showStatePicker() {
    String searchQuery = '';
    Get.bottomSheet(
      StatefulBuilder(
        builder: (ctx, setModalState) {
          final filtered = _indianStates
              .where((s) => s.toLowerCase().contains(searchQuery.toLowerCase().trim()))
              .toList();
          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
            clipBehavior: Clip.antiAlias,
            child: Container(
              constraints: BoxConstraints(maxHeight: 0.75.sh),
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                ),
                SizedBox(height: 14.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Select State / Union Territory',
                      style: GoogleFonts.poppins(fontSize: 15.sp, fontWeight: FontWeight.bold, color: _navy),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Get.back(),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
                SizedBox(height: 10.h),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: _border),
                  ),
                  child: TextField(
                    autofocus: true,
                    style: GoogleFonts.poppins(fontSize: 13.sp, color: _navy),
                    decoration: InputDecoration(
                      hintText: 'Search State or UT...',
                      hintStyle: GoogleFonts.poppins(fontSize: 12.sp, color: _grey),
                      prefixIcon: Icon(Icons.search_rounded, color: _green, size: 20.sp),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                    ),
                    onChanged: (val) {
                      setModalState(() => searchQuery = val);
                    },
                  ),
                ),
                SizedBox(height: 12.h),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Text('No states found', style: GoogleFonts.poppins(fontSize: 12.sp, color: _grey)),
                        )
                      : ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey.shade100),
                          itemBuilder: (_, idx) {
                            final st = filtered[idx];
                            final isSel = _stateCtrl.text.trim().toLowerCase() == st.toLowerCase();
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                              title: Text(
                                st,
                                style: GoogleFonts.poppins(
                                  fontSize: 13.sp,
                                  fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                  color: isSel ? _green : _navy,
                                ),
                              ),
                              trailing: isSel ? Icon(Icons.check_circle_rounded, color: _green, size: 18.sp) : null,
                              onTap: () {
                                setState(() {
                                  _stateCtrl.text = st;
                                  _updateCityOptionsForState(st);
                                });
                                Get.back();
                                Future.delayed(const Duration(milliseconds: 280), () {
                                  if (mounted) _showCityPicker();
                                });
                              },
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    ),
    isScrollControlled: true,
  );
}

  void _showCityPicker() {
    String searchQuery = '';
    Get.bottomSheet(
      StatefulBuilder(
        builder: (ctx, setModalState) {
          final stateName = _stateCtrl.text.trim();
          final baseList = _cityOptions.isNotEmpty
              ? _cityOptions
              : (stateName.isNotEmpty && _stateCitiesMap.containsKey(stateName)
                  ? _stateCitiesMap[stateName]!
                  : ['Ambala', 'Gurugram', 'Delhi NCR', 'Noida', 'Bengaluru', 'Mumbai', 'Indore', 'Jaipur', 'Patna']);

          final filtered = baseList
              .where((c) => c.toLowerCase().contains(searchQuery.toLowerCase().trim()))
              .toList();

          final cleanQuery = searchQuery.trim();
          final bool exactMatch = filtered.any((c) => c.toLowerCase() == cleanQuery.toLowerCase());

          return Material(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
            clipBehavior: Clip.antiAlias,
            child: Container(
              constraints: BoxConstraints(maxHeight: 0.75.sh),
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                  ),
                  SizedBox(height: 14.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          stateName.isNotEmpty ? 'Select City in $stateName' : 'Select City',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: 15.sp, fontWeight: FontWeight.bold, color: _navy),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Get.back(),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  SizedBox(height: 10.h),
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: _border),
                    ),
                    child: TextField(
                      autofocus: true,
                      style: GoogleFonts.poppins(fontSize: 13.sp, color: _navy),
                      decoration: InputDecoration(
                        hintText: 'Search city or enter custom city...',
                        hintStyle: GoogleFonts.poppins(fontSize: 12.sp, color: _grey),
                        prefixIcon: Icon(Icons.search_rounded, color: _green, size: 20.sp),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                      ),
                      onChanged: (val) {
                        setModalState(() => searchQuery = val);
                      },
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Expanded(
                    child: ListView(
                      children: [
                        if (cleanQuery.isNotEmpty && !exactMatch) ...[
                          ListTile(
                            dense: true,
                            leading: Icon(Icons.add_location_alt_rounded, color: _green, size: 20.sp),
                            title: Text(
                              'Use "$cleanQuery" as City',
                              style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _green),
                            ),
                            subtitle: Text('Custom city', style: GoogleFonts.poppins(fontSize: 11.sp, color: _grey)),
                            onTap: () {
                              setState(() {
                                if (!_cityOptions.contains(cleanQuery)) {
                                  _cityOptions.insert(0, cleanQuery);
                                }
                                _city = cleanQuery;
                              });
                              Get.back();
                            },
                          ),
                          Divider(height: 1, color: Colors.grey.shade100),
                        ],
                        ...filtered.map((ct) {
                          final isSel = _city.trim().toLowerCase() == ct.toLowerCase();
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 2.h),
                            title: Text(
                              ct,
                              style: GoogleFonts.poppins(
                                fontSize: 13.sp,
                                fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                                color: isSel ? _green : _navy,
                              ),
                            ),
                            trailing: isSel ? Icon(Icons.check_circle_rounded, color: _green, size: 18.sp) : null,
                            onTap: () {
                              setState(() {
                                if (!_cityOptions.contains(ct)) {
                                  _cityOptions.insert(0, ct);
                                }
                                _city = ct;
                              });
                              Get.back();
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
      isScrollControlled: true,
    );
  }

  Future<void> _pickDocuments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
        allowMultiple: true,
      );
      if (result != null && result.files.isNotEmpty) {
        setState(() {
          for (final f in result.files) {
            if (f.path != null) {
              _documents.add(File(f.path!));
            }
          }
        });
        AppToast.showSuccess('${result.files.length} document(s) uploaded successfully.');
      }
    } catch (_) {
      AppToast.showError('Could not open file picker for documents.');
    }
  }

  // ==========================================================================
  // BUILD METHOD
  // ==========================================================================
  @override
  Widget build(BuildContext context) {
    if (_currentStep == _totalSteps) return _buildSuccessScreen();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (_currentStep > 0) {
          await _saveDraft(showToast: false);
          if (mounted) setState(() => _currentStep--);
        } else {
          if (_hasAnyDraftData()) {
            await _saveDraft(showToast: false);
          }
          Get.back();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleSpacing: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: _navy, size: 18.sp),
            onPressed: () async {
              if (_currentStep > 0) {
                await _saveDraft(showToast: false);
                if (mounted) setState(() => _currentStep--);
              } else {
                if (_hasAnyDraftData()) {
                  await _saveDraft(showToast: false);
                }
                Get.back();
              }
            },
          ),
          title: Text(
            _isPartnerFlow ? 'Agent Property Listing' : 'Add Property',
            style: GoogleFonts.poppins(fontSize: 16.sp, fontWeight: FontWeight.w700, color: _navy),
          ),
          actions: [
            TextButton.icon(
              onPressed: () => _saveDraft(showToast: true, navigateBackOnSave: true),
              icon: Icon(Icons.bookmark_outline_rounded, size: 16.sp, color: _green),
              label: Text(
                'Save Draft',
                style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
              ),
            ),
            SizedBox(width: 8.w),
          ],
        ),
        body: GestureDetector(
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 30.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderProgress(),
                SizedBox(height: 18.h),
                _buildStepContent(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  // ==========================================================================
  // PROGRESS & STEP HEADER
  // ==========================================================================
  static const List<String> _stepNames = [
    'Property Type',
    'Location & Society',
    'Price & Terms',
    'Config & Area',
    'Media & Photos',
    'Review & Submit',
  ];

  Widget _buildHeaderProgress() {
    final stepTitle = _stepNames[_currentStep];
    final pct = _completionPercentage;

    return Container(
      padding: EdgeInsets.all(14.r),
      decoration: BoxDecoration(
        color: _bgGrey,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Step ${_currentStep + 1} of $_totalSteps: $stepTitle',
                style: GoogleFonts.poppins(fontSize: 12.5.sp, fontWeight: FontWeight.w700, color: _navy),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: _greenLight,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  '$pct% Completed',
                  style: GoogleFonts.poppins(fontSize: 11.sp, fontWeight: FontWeight.w700, color: _green),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: pct / 100.0,
              minHeight: 6.h,
              backgroundColor: _border,
              valueColor: const AlwaysStoppedAnimation<Color>(_green),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1PropertyType();
      case 1:
        return _buildStep2Location();
      case 2:
        return _buildStep3Price();
      case 3:
        return _buildStep4ConfigAndArea();
      case 4:
        return _buildStep5Media();
      default:
        return _buildStep6Review();
    }
  }

  // ==========================================================================
  // STEP 1: PROPERTY TYPE
  // ==========================================================================
  Widget _buildStep1PropertyType() {
    final isRent = _listingType == 'Rent';
    final isResidential = _buildingType == 'Residential';

    final propTypes = isResidential
        ? [..._residentialTypes, if (isRent) 'PG']
        : _commercialTypes;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Listing & Property Type'),
        _subtitle('Specify whether you are selling or renting, and pick property category.'),
        SizedBox(height: 16.h),

        // 1. Listing Type (Sale / Rent)
        _sectionLabel('1. Listing Type'),
        SizedBox(height: 8.h),
        Row(
          children: [
            Expanded(
              child: _choiceButton(
                label: 'Sale',
                icon: Icons.sell_outlined,
                isSelected: _listingType == 'Sale',
                onTap: () => _checkActiveEditRestriction(() {
                  setState(() {
                    _listingType = 'Sale';
                    if (_selectedPropertyType == 'PG') _selectedPropertyType = 'Apartment';
                  });
                }),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _choiceButton(
                label: 'Rent',
                icon: Icons.vpn_key_outlined,
                isSelected: _listingType == 'Rent',
                onTap: () => _checkActiveEditRestriction(() {
                  setState(() => _listingType = 'Rent');
                }),
              ),
            ),
          ],
        ),
        SizedBox(height: 18.h),

        // 2. Building Type (Residential / Commercial)
        _sectionLabel('2. Building Type'),
        SizedBox(height: 8.h),
        Row(
          children: [
            Expanded(
              child: _choiceButton(
                label: 'Residential',
                icon: Icons.home_work_outlined,
                isSelected: _buildingType == 'Residential',
                onTap: () => _checkActiveEditRestriction(() {
                  setState(() {
                    _buildingType = 'Residential';
                    _selectedPropertyType = 'Apartment';
                    _selectedAmenities.clear();
                  });
                }),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _choiceButton(
                label: 'Commercial',
                icon: Icons.business_outlined,
                isSelected: _buildingType == 'Commercial',
                onTap: () => _checkActiveEditRestriction(() {
                  setState(() {
                    _buildingType = 'Commercial';
                    _selectedPropertyType = 'Office Space';
                    _selectedAmenities.removeWhere((a) => !_commercialAmenities.contains(a));
                  });
                }),
              ),
            ),
          ],
        ),
        SizedBox(height: 18.h),

        // 3. Property Type
        _sectionLabel(isResidential ? '3. Residential Property Type' : '3. Commercial Property Type'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 10.w,
          runSpacing: 10.h,
          children: propTypes.map((type) {
            final isSel = _selectedPropertyType == type;
            return ChoiceChip(
              label: Text(type),
              selected: isSel,
              onSelected: (val) {
                if (val) {
                  setState(() {
                    _selectedPropertyType = type;
                    // Auto-adjust area row for plot
                    if (_isPlot && _areaRows.isNotEmpty) {
                      _areaRows.first.type = 'Plot Area';
                    }
                  });
                }
              },
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.sp,
                fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                color: isSel ? _green : _navy,
              ),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
                side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
              ),
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
            );
          }).toList(),
        ),

        // If PG under Rent is selected -> show PG specific options
        if (_isPG && isRent) ...[
          SizedBox(height: 22.h),
          Container(
            padding: EdgeInsets.all(14.r),
            decoration: BoxDecoration(
              color: _greenLight.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: _green.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.hotel_rounded, color: _green, size: 20.sp),
                    SizedBox(width: 8.w),
                    Text('PG Details & Facilities',
                        style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy)),
                  ],
                ),
                SizedBox(height: 12.h),

                _label('Available For:'),
                SizedBox(height: 6.h),
                Wrap(
                  spacing: 8.w,
                  children: _pgAvailableForOptions.map((opt) {
                    final sel = _pgAvailableFor == opt;
                    return ChoiceChip(
                      label: Text(opt),
                      selected: sel,
                      onSelected: (_) => setState(() => _pgAvailableFor = opt),
                      selectedColor: _green,
                      backgroundColor: Colors.white,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : _navy,
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 12.h),

                _label('Room Type:'),
                SizedBox(height: 6.h),
                Wrap(
                  spacing: 8.w,
                  children: _pgRoomTypeOptions.map((opt) {
                    final sel = _pgRoomType == opt;
                    return ChoiceChip(
                      label: Text(opt),
                      selected: sel,
                      onSelected: (_) => setState(() => _pgRoomType = opt),
                      selectedColor: _green,
                      backgroundColor: Colors.white,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : _navy,
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 12.h),

                _label('Food Charges Included:'),
                SizedBox(height: 6.h),
                Wrap(
                  spacing: 8.w,
                  children: _pgFoodChargesOptions.map((opt) {
                    final sel = _pgFoodCharges == opt;
                    return ChoiceChip(
                      label: Text(opt),
                      selected: sel,
                      onSelected: (_) => setState(() => _pgFoodCharges = opt),
                      selectedColor: _green,
                      backgroundColor: Colors.white,
                      labelStyle: GoogleFonts.poppins(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: sel ? Colors.white : _navy,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // ==========================================================================
  // STEP 2: LOCATION & PROJECT
  // ==========================================================================
  Widget _buildStep2Location() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Location & Project'),
        _subtitle('Set state, city, locality / society and address of the property.'),
        SizedBox(height: 14.h),

        // Quick Auto-Fill Action Banner (GPS & Map)
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDF4),
            borderRadius: BorderRadius.circular(14.r),
            border: Border.all(color: const Color(0xFFCBEFE0)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: _green, size: 16.sp),
                  SizedBox(width: 6.w),
                  Text(
                    'Quick Auto-Fill Location',
                    style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.bold, color: _navy),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isFetchingCurrentLocation ? null : _fetchCurrentLocation,
                      icon: _isFetchingCurrentLocation
                          ? SizedBox(width: 14.sp, height: 14.sp, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Icon(Icons.my_location_rounded, size: 15.sp, color: Colors.white),
                      label: Text(
                        _isFetchingCurrentLocation ? 'Fetching...' : 'Current Location',
                        style: GoogleFonts.poppins(fontSize: 11.sp, fontWeight: FontWeight.w600, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
                        elevation: 0,
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isGeocoding ? null : _pickOnMap,
                      icon: Icon(Icons.map_rounded, color: _green, size: 15.sp),
                      label: Text(
                        _latitude != null ? 'Pin Selected' : 'Pick on Map',
                        style: GoogleFonts.poppins(fontSize: 11.sp, fontWeight: FontWeight.w600, color: _green),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _green, width: 1.2),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 8.w),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: 14.h),

        // Searchable State Dropdown Picker
        _label('State / Union Territory', required: true),
        SizedBox(height: 6.h),
        InkWell(
          onTap: _showStatePicker,
          borderRadius: BorderRadius.circular(10.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: _border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _stateCtrl.text.trim().isNotEmpty
                        ? _stateCtrl.text.trim()
                        : 'Select State / Union Territory',
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight: _stateCtrl.text.trim().isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                      color: _stateCtrl.text.trim().isNotEmpty ? _navy : _grey,
                    ),
                  ),
                ),
                Icon(Icons.arrow_drop_down_rounded, color: _navy, size: 24.sp),
              ],
            ),
          ),
        ),
        SizedBox(height: 14.h),

        // City Search / Selector
        _label('City', required: true),
        SizedBox(height: 6.h),
        InkWell(
          onTap: _showCityPicker,
          borderRadius: BorderRadius.circular(10.r),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 13.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: _border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    _city.isNotEmpty ? _city : 'Select City',
                    style: GoogleFonts.poppins(
                      fontSize: 13.sp,
                      fontWeight: _city.isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                      color: _city.isNotEmpty ? _navy : _grey,
                    ),
                  ),
                ),
                Icon(Icons.arrow_drop_down_rounded, color: _navy, size: 24.sp),
              ],
            ),
          ),
        ),
        SizedBox(height: 14.h),

        // Locality / Society Search with auto-suggestions
        _label('Locality / Society', required: true),
        SizedBox(height: 6.h),
        _textField(
          controller: _localityCtrl,
          hint: 'Search locality or society (e.g. Sector 9, DLF Phase 1)',
          prefixIcon: Icons.search_rounded,
        ),
        if (_matchedLocalities.isNotEmpty) ...[
          SizedBox(height: 6.h),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: _border),
            ),
            child: Column(
              children: _matchedLocalities.map((loc) {
                return ListTile(
                  dense: true,
                  leading: Icon(Icons.location_on_outlined, color: _green, size: 18.sp),
                  title: Text(loc, style: GoogleFonts.poppins(fontSize: 12.sp, color: _navy)),
                  onTap: () {
                    setState(() {
                      _localityCtrl.text = loc;
                      _matchedLocalities = [];
                    });
                  },
                );
              }).toList(),
            ),
          ),
        ],
        SizedBox(height: 14.h),

        // Pincode with Auto-Geocoding
        _label('Pincode (6 Digits)'),
        SizedBox(height: 6.h),
        _textField(
          controller: _pincodeCtrl,
          hint: 'e.g. 134003',
          keyboardType: TextInputType.number,
          maxLength: 6,
          suffix: _isGeocoding
              ? Padding(
                  padding: EdgeInsets.all(12.r),
                  child: SizedBox(
                    width: 16.sp,
                    height: 16.sp,
                    child: const CircularProgressIndicator(strokeWidth: 2, color: _green),
                  ),
                )
              : null,
          onChanged: (v) {
            if (v.trim().length == 6) _geocodePincode(v.trim());
          },
        ),
        SizedBox(height: 10.h),

        // Street Address
        _label('Full Street Address'),
        SizedBox(height: 6.h),
        _textField(
          controller: _addressCtrl,
          hint: 'House/Flat No, Tower, Building, Road name',
          maxLines: 2,
        ),
        SizedBox(height: 14.h),

        // Landmark
        _label('Landmark (Optional)'),
        SizedBox(height: 6.h),
        _textField(
          controller: _landmarkCtrl,
          hint: 'Near Metro Station, Opposite City Park, etc.',
        ),
        SizedBox(height: 14.h),

        // Map Picker Button with Auto Reverse Geocoding
        OutlinedButton.icon(
          onPressed: _isGeocoding ? null : _pickOnMap,
          icon: Icon(Icons.map_rounded, color: _green, size: 18.sp),
          label: Text(
            _latitude != null ? 'Pin Set: ${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}' : 'Select Exact Pin on Map',
            style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: _green),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
          ),
        ),
      ],
    );
  }

  // ==========================================================================
  // STEP 3: PRICE & FINANCIAL DETAILS
  // ==========================================================================
  Widget _buildStep3Price() {
    final isSale = _listingType == 'Sale';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(isSale ? 'Sale Price & Advantages' : 'Rental Price & Terms'),
        _subtitle(isSale
            ? 'Set sale price, price advantages, possession and ownership.'
            : 'Set monthly rent, maintenance, security deposit and availability.'),
        SizedBox(height: 16.h),

        // 1. Property Price / Rent
        _label(isSale ? 'Property Price (₹)' : 'Monthly Rent (₹)', required: true),
        SizedBox(height: 6.h),
        _textField(
          controller: _priceCtrl,
          hint: isSale ? 'e.g. 7500000' : 'e.g. 25000',
          keyboardType: TextInputType.number,
          prefixIcon: Icons.currency_rupee_rounded,
          onChanged: (_) => setState(() {}),
        ),
        if (_priceCtrl.text.isNotEmpty) ...[
          SizedBox(height: 4.h),
          Text(
            _formatPricePreview(double.tryParse(_priceCtrl.text.trim()) ?? 0),
            style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: _green),
          ),
        ],
        SizedBox(height: 16.h),

        // If SALE -> All Inclusive / Base Price
        if (isSale) ...[
          _label('Price Basis:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: ['All Inclusive', 'Base Price'].map((basis) {
              final isSel = _priceBasis == basis;
              return ChoiceChip(
                label: Text(basis),
                selected: isSel,
                onSelected: (_) => setState(() => _priceBasis = basis),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 18.h),

          // Price Advantages (Select / Deselect)
          _label('Price Advantages (Select applicable):'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _priceAdvantagesList.map((tag) {
              final isSel = _selectedPriceAdvantages.contains(tag);
              return FilterChip(
                label: Text(tag),
                selected: isSel,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedPriceAdvantages.add(tag);
                    } else {
                      _selectedPriceAdvantages.remove(tag);
                    }
                  });
                },
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.4 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 18.h),

          // Possession Status
          _label('Possession Status:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 10.w,
            children: _possessionStatuses.map((ps) {
              final isSel = _possessionStatus == ps;
              return ChoiceChip(
                label: Text(ps),
                selected: isSel,
                onSelected: (_) => setState(() => _possessionStatus = ps),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 18.h),

          // Transaction Type (Resale / New Booking)
          _label('Transaction Type:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 10.w,
            children: _saleTransactionTypes.map((tx) {
              final isSel = _saleTransactionType == tx;
              return ChoiceChip(
                label: Text(tx),
                selected: isSel,
                onSelected: (_) => setState(() => _saleTransactionType = tx),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 18.h),

          // Ownership Type
          _label('Ownership Type:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 10.w,
            children: _ownershipTypes.map((own) {
              final isSel = _ownershipType == own;
              return ChoiceChip(
                label: Text(own),
                selected: isSel,
                onSelected: (_) => setState(() => _ownershipType = own),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
        ],

        // If RENT -> Rent Terms
        if (!isSale) ...[
          // Payment Frequency
          _label('Payment Frequency:'),
          SizedBox(height: 6.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: _bgGrey,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: _border),
            ),
            child: Row(
              children: [
                Icon(Icons.event_repeat_rounded, color: _green, size: 18.sp),
                SizedBox(width: 8.w),
                Text('Per Month', style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy)),
              ],
            ),
          ),
          SizedBox(height: 16.h),

          // Maintenance
          _label('Maintenance:'),
          SizedBox(height: 6.h),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: _textField(
                  controller: _maintenanceCtrl,
                  hint: 'Amount (e.g. 2000)',
                  keyboardType: TextInputType.number,
                ),
              ),
              SizedBox(width: 10.w),
              Expanded(
                flex: 2,
                child: _dropdown(
                  value: _maintenanceBasis,
                  items: _maintenanceBasisOptions,
                  onChanged: (v) => setState(() => _maintenanceBasis = v),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _maintenanceIncludedInPrice,
            onChanged: (val) => setState(() => _maintenanceIncludedInPrice = val ?? false),
            title: Text(
              'Maintenance included in rent price',
              style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w500, color: _navy),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: _green,
          ),
          SizedBox(height: 14.h),

          // Security Deposit
          _label('Security Deposit:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            children: _securityDepositOptions.map((opt) {
              final isSel = _securityDepositType == opt;
              return ChoiceChip(
                label: Text(opt),
                selected: isSel,
                onSelected: (_) => setState(() => _securityDepositType = opt),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          if (_securityDepositType == 'Other') ...[
            SizedBox(height: 10.h),
            _textField(
              controller: _customDepositCtrl,
              hint: 'Enter custom deposit amount (₹)',
              keyboardType: TextInputType.number,
              prefixIcon: Icons.currency_rupee_rounded,
            ),
          ],
          SizedBox(height: 16.h),

          // Available From
          _label('Available From:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: ['Immediately', 'Later'].map((af) {
              final isSel = _availableFrom == af;
              return ChoiceChip(
                label: Text(af),
                selected: isSel,
                onSelected: (_) => setState(() => _availableFrom = af),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          if (_availableFrom == 'Later') ...[
            SizedBox(height: 10.h),
            InkWell(
              onTap: () async {
                final now = DateTime.now();
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _availableDate ?? now.add(const Duration(days: 7)),
                  firstDate: now,
                  lastDate: now.add(const Duration(days: 365)),
                );
                if (picked != null) setState(() => _availableDate = picked);
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, color: _green, size: 18.sp),
                    SizedBox(width: 8.w),
                    Text(
                      _availableDate != null
                          ? '${_availableDate!.day}/${_availableDate!.month}/${_availableDate!.year}'
                          : 'Select Available Date',
                      style: GoogleFonts.poppins(fontSize: 12.sp, color: _navy),
                    ),
                  ],
                ),
              ),
            ),
          ],
          SizedBox(height: 16.h),

          // Suited For (Students, Working Professionals, Any)
          _label('Suited For:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            children: _suitedForList.map((st) {
              final isSel = _selectedSuitedFor.contains(st);
              return FilterChip(
                label: Text(st),
                selected: isSel,
                onSelected: (val) {
                  setState(() {
                    if (st == 'Any') {
                      _selectedSuitedFor.clear();
                      if (val) _selectedSuitedFor.add('Any');
                    } else {
                      _selectedSuitedFor.remove('Any');
                      if (val) {
                        _selectedPriceAdvantages; // no-op
                        _selectedSuitedFor.add(st);
                      } else {
                        _selectedSuitedFor.remove(st);
                      }
                    }
                  });
                },
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.4 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  // ==========================================================================
  // STEP 4: CONFIGURATION, AREA & SPACES (CATEGORY ADAPTIVE)
  // ==========================================================================
  Widget _buildStep4ConfigAndArea() {
    final String stepSubtitleText = _isPlot
        ? 'Set plot dimensions, facing, road access and allowed floors.'
        : _isCommercialOffice
            ? 'Configure office fitout, workstations, cabins and washrooms.'
            : _isCommercialRetail
                ? 'Specify frontage width, floor in complex and customer parking.'
                : _isWarehouse
                    ? 'Specify ceiling height, power capacity, truck access and flooring.'
                    : _isVilla
                        ? 'Set villa floors, BHK, garden, terrace and car parking.'
                        : 'Specify BHK, bathrooms, balconies, floor and furnishings.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Space & Configuration'),
        _subtitle(stepSubtitleText),
        SizedBox(height: 16.h),

        // 1. Category-Adaptive Configuration Section
        if (_isPlot)
          _buildPlotSpecs()
        else if (_isCommercialOffice)
          _buildCommercialOfficeSpecs()
        else if (_isCommercialRetail)
          _buildCommercialRetailSpecs()
        else if (_isWarehouse)
          _buildWarehouseSpecs()
        else if (_isVilla)
          _buildVillaSpecs()
        else
          _buildApartmentSpecs(),

        SizedBox(height: 18.h),

        // 2. Area Details (Dynamic Multiple Rows)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: _label('Area Details', required: true)),
            SizedBox(width: 8.w),
            Text(
              'Select primary area for display',
              style: GoogleFonts.poppins(fontSize: 10.5.sp, color: _grey),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        ..._areaRows.asMap().entries.map((entry) {
          final idx = entry.key;
          final row = entry.value;
          final availableAreaTypes = _isPlot
              ? ['Plot Area', 'Carpet Area']
              : (_isCommercialOffice || _isCommercialRetail || _isWarehouse
                  ? ['Carpet Area', 'Super Built-up Area', 'Built-up Area', 'Plot Area']
                  : _areaTypes);
          return Container(
            margin: EdgeInsets.only(bottom: 12.h),
            padding: EdgeInsets.all(12.r),
            decoration: BoxDecoration(
              color: row.isPrimary ? _greenLight.withValues(alpha: 0.3) : _bgGrey,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: row.isPrimary ? _green : _border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _textField(
                        controller: row.sizeCtrl,
                        hint: 'Size (e.g. 1450)',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      flex: 2,
                      child: _dropdown(
                        value: row.unit,
                        items: _areaUnits,
                        onChanged: (v) => setState(() => row.unit = v),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Row(
                  children: [
                    Expanded(
                      child: _dropdown(
                        value: row.type,
                        items: availableAreaTypes,
                        onChanged: (v) => setState(() => row.type = v),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    InkWell(
                      onTap: () {
                        setState(() {
                          for (final r in _areaRows) {
                            r.isPrimary = false;
                          }
                          row.isPrimary = true;
                        });
                      },
                      child: Row(
                        children: [
                          Icon(
                            row.isPrimary ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                            color: row.isPrimary ? _green : _grey,
                            size: 18.sp,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            'Display',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5.sp,
                              fontWeight: row.isPrimary ? FontWeight.w700 : FontWeight.w500,
                              color: row.isPrimary ? _green : _navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_areaRows.length > 1) ...[
                      SizedBox(width: 8.w),
                      IconButton(
                        icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade400, size: 20.sp),
                        onPressed: () {
                          setState(() {
                            row.dispose();
                            _areaRows.removeAt(idx);
                            if (_areaRows.isNotEmpty && !_areaRows.any((r) => r.isPrimary)) {
                              _areaRows.first.isPrimary = true;
                            }
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        }),

        // Add More Area Types button
        OutlinedButton.icon(
          onPressed: () {
            setState(() {
              _areaRows.add(AreaDetailRow(
                unit: _isPlot ? 'Sq. Yd.' : 'Sq. Ft.',
                type: _isPlot ? 'Plot Area' : 'Carpet Area',
                isPrimary: false,
              ));
            });
          },
          icon: Icon(Icons.add_rounded, color: _green, size: 18.sp),
          label: Text(
            'Add More Area Types',
            style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: _green),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
          ),
        ),
        SizedBox(height: 16.h),

        // Property Dimensions (Optional) + Calculate Area (only when manual area is empty)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label('Property Dimensions (Optional)'),
            Builder(builder: (_) {
              final l = double.tryParse(_propertyLengthCtrl.text.trim()) ?? 0;
              final w = double.tryParse(_propertyWidthCtrl.text.trim()) ?? 0;
              final primary = _areaRows.isNotEmpty ? _areaRows.first : null;
              final manualEmpty = primary == null || (double.tryParse(primary.sizeCtrl.text.trim()) ?? 0) <= 0;
              if (l <= 0 || w <= 0 || !manualEmpty) return const SizedBox.shrink();
              return TextButton.icon(
                onPressed: () {
                  setState(() {
                    if (_areaRows.isNotEmpty) {
                      final calc = l * w;
                      _areaRows.first.sizeCtrl.text =
                          calc == calc.roundToDouble() ? calc.toInt().toString() : calc.toStringAsFixed(2);
                      _areaRows.first.unit = _dimensionUnit == 'Meter' ? 'Sq. M.' : 'Sq. Ft.';
                    }
                  });
                },
                icon: Icon(Icons.calculate_outlined, size: 15.sp, color: _green),
                label: Text(
                  'Calculate Area',
                  style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: _green),
                ),
              );
            }),
          ],
        ),
        SizedBox(height: 6.h),
        Row(
          children: [
            Expanded(
              child: _textField(
                controller: _propertyLengthCtrl,
                hint: 'Length',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _textField(
                controller: _propertyWidthCtrl,
                hint: 'Width',
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _dropdown(
                value: _dimensionUnit,
                items: const ['Feet', 'Meter'],
                onChanged: (v) => setState(() => _dimensionUnit = v),
              ),
            ),
          ],
        ),
        SizedBox(height: 20.h),

        // 3. Additional Space Options (ONLY FOR RESIDENTIAL APARTMENT & VILLA)
        if (_isApartment || _isVilla) ...[
          _label('Additional Space Options (Select applicable):'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _additionalSpacesList.map((space) {
              final isSel = _selectedAdditionalSpaces.contains(space);
              return FilterChip(
                label: Text(space),
                selected: isSel,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedAdditionalSpaces.add(space);
                    } else {
                      _selectedAdditionalSpaces.remove(space);
                    }
                  });
                },
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.4 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 11.5.sp,
                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 20.h),

          // Furnishing Status
          _label('Furnishing Status:'),
          SizedBox(height: 8.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _furnishingStatuses.map((st) {
              final isSel = _furnishing == st;
              return ChoiceChip(
                label: Text(st),
                selected: isSel,
                onSelected: (_) {
                  setState(() => _furnishing = st);
                  if (st == 'Unfurnished') {
                    _furnishingQuantities.updateAll((key, val) => 0);
                    _customFurnishingItems.clear();
                  } else {
                    _openFurnishingDetailsPanel();
                  }
                },
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10.r),
                  side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
                ),
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: FontWeight.w600,
                  color: isSel ? _green : _navy,
                ),
              );
            }).toList(),
          ),

          if (_furnishing != 'Unfurnished') ...[
            SizedBox(height: 12.h),
            InkWell(
              onTap: _openFurnishingDetailsPanel,
              borderRadius: BorderRadius.circular(10.r),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: _greenLight.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: _green.withValues(alpha: 0.4)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.chair_outlined, color: _green, size: 20.sp),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        'Furnishing Details (${_furnishingQuantities.values.where((q) => q > 0).length + _customFurnishingItems.length} items configured)',
                        style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
                      ),
                    ),
                    Text('Edit Items', style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w700, color: _navy)),
                  ],
                ),
              ),
            ),
          ],
        ],

        // Amenities & Features Section (Default selectable + Custom typing) - Only for Commercial/Non-Residential
        if (_buildingType != 'Residential') ...[
          SizedBox(height: 20.h),
          _label('Amenities & Features'),
          SizedBox(height: 4.h),
          Text(
            'Select amenities available or type custom ones below.',
            style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _grey),
          ),
          SizedBox(height: 10.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: _currentDefaultAmenities.map((amenity) {
              final isSel = _selectedAmenities.contains(amenity);
              return FilterChip(
                label: Text(amenity),
                selected: isSel,
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedAmenities.add(amenity);
                    } else {
                      _selectedAmenities.remove(amenity);
                    }
                  });
                },
                backgroundColor: Colors.white,
                selectedColor: _greenLight,
                checkmarkColor: _green,
                labelStyle: GoogleFonts.poppins(
                  fontSize: 12.sp,
                  fontWeight: isSel ? FontWeight.w600 : FontWeight.normal,
                  color: isSel ? _green : _navy,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  side: BorderSide(color: isSel ? _green : _border),
                ),
              );
            }).toList(),
          ),
          if (_selectedAmenities.difference(_currentDefaultAmenities.toSet()).isNotEmpty) ...[
            SizedBox(height: 10.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: _selectedAmenities.difference(_currentDefaultAmenities.toSet()).map((custom) {
                return Chip(
                  label: Text(custom),
                  backgroundColor: _greenLight,
                  labelStyle: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
                  deleteIcon: Icon(Icons.close, size: 14.sp, color: _green),
                  onDeleted: () => setState(() => _selectedAmenities.remove(custom)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: const BorderSide(color: _green)),
                );
              }).toList(),
            ),
          ],
          SizedBox(height: 12.h),
          // Custom Amenity Add Field
          Row(
            children: [
              Expanded(
                child: _textField(
                  controller: _customAmenityCtrl,
                  hint: 'Type custom amenity (e.g. EV Charging, Club)',
                ),
              ),
              SizedBox(width: 8.w),
              ElevatedButton(
                onPressed: () {
                  final txt = _customAmenityCtrl.text.trim();
                  if (txt.isNotEmpty) {
                    setState(() {
                      _selectedAmenities.add(txt);
                      _customAmenityCtrl.clear();
                    });
                    AppToast.showSuccess('Amenity added.');
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                ),
                child: Text('+ Add', style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ==========================================================================
  // 1. PLOT / LAND SPECIFICATIONS
  // ==========================================================================
  Widget _buildPlotSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Plot Dimensions (in Feet)'),
        SizedBox(height: 8.h),
        Row(
          children: [
            Expanded(
              child: _textField(
                controller: _plotFrontWidthCtrl,
                hint: 'Front / Width (ft)',
                keyboardType: TextInputType.number,
                prefixIcon: Icons.swap_horiz_rounded,
                onChanged: (_) => setState(() {}),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _textField(
                controller: _plotDepthLengthCtrl,
                hint: 'Depth / Length (ft)',
                keyboardType: TextInputType.number,
                prefixIcon: Icons.swap_vert_rounded,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Facing Direction'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _plotFacing,
                    items: _facingOptions,
                    onChanged: (v) => setState(() => _plotFacing = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Facing Road Width (ft)'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _plotRoadWidthCtrl,
                    hint: 'e.g. 30 ft',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.add_road_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Open Sides:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          children: _openSidesOptions.map((side) {
            final isSel = _openSides == side;
            return ChoiceChip(
              label: Text('$side ${side == "1" ? "Side" : "Sides"} Open'),
              selected: isSel,
              onSelected: (_) => setState(() => _openSides = side),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
                side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
              ),
              labelStyle: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                color: isSel ? _green : _navy,
              ),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        _label('Floors Construction Allowed:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: _constructionAllowedOptions.map((opt) {
            final isSel = _constructionAllowedFloors == opt;
            return ChoiceChip(
              label: Text(opt),
              selected: isSel,
              onSelected: (_) => setState(() => _constructionAllowedFloors = opt),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
                side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
              ),
              labelStyle: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                color: isSel ? _green : _navy,
              ),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        _label('Plot Features & Boundaries:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            FilterChip(
              label: const Text('Corner Plot'),
              avatar: Icon(Icons.turn_right_rounded, size: 16.sp, color: _isCornerPlot ? _green : _grey),
              selected: _isCornerPlot,
              onSelected: (val) => setState(() => _isCornerPlot = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _isCornerPlot ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _isCornerPlot ? FontWeight.w600 : FontWeight.w500, color: _isCornerPlot ? _green : _navy),
            ),
            FilterChip(
              label: const Text('Boundary Wall Made'),
              avatar: Icon(Icons.fence_rounded, size: 16.sp, color: _hasBoundaryWall ? _green : _grey),
              selected: _hasBoundaryWall,
              onSelected: (val) => setState(() => _hasBoundaryWall = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _hasBoundaryWall ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _hasBoundaryWall ? FontWeight.w600 : FontWeight.w500, color: _hasBoundaryWall ? _green : _navy),
            ),
            FilterChip(
              label: const Text('Gated Township / Colony'),
              avatar: Icon(Icons.security_rounded, size: 16.sp, color: _isGatedColony ? _green : _grey),
              selected: _isGatedColony,
              onSelected: (val) => setState(() => _isGatedColony = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _isGatedColony ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _isGatedColony ? FontWeight.w600 : FontWeight.w500, color: _isGatedColony ? _green : _navy),
            ),
          ],
        ),
        if (_buildingType == 'Commercial') ...[
          SizedBox(height: 14.h),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label(_isIndustrialPlot ? 'Permitted Land Use' : 'Land Use'),
                    SizedBox(height: 6.h),
                    _dropdown(
                      value: _landUseOptions.contains(_landUse)
                          ? _landUse
                          : (_isIndustrialPlot ? 'Industrial' : 'Commercial'),
                      items: _landUseOptions,
                      onChanged: (v) => setState(() => _landUse = v),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Road Access'),
                    SizedBox(height: 6.h),
                    _dropdown(
                      value: _roadAccessOptions.contains(_roadAccess) ? _roadAccess : 'Direct Access',
                      items: _roadAccessOptions,
                      onChanged: (v) => setState(() => _roadAccess = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isIndustrialPlot) ...[
            SizedBox(height: 12.h),
            Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: [
                FilterChip(
                  label: const Text('Power Available'),
                  avatar: Icon(Icons.bolt_rounded, size: 16.sp, color: _powerAvailable ? _green : _grey),
                  selected: _powerAvailable,
                  onSelected: (val) => setState(() => _powerAvailable = val),
                  selectedColor: _greenLight,
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _powerAvailable ? _green : _border)),
                  labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _powerAvailable ? FontWeight.w600 : FontWeight.w500, color: _powerAvailable ? _green : _navy),
                ),
                FilterChip(
                  label: const Text('Water Available'),
                  avatar: Icon(Icons.water_drop_outlined, size: 16.sp, color: _waterAvailable ? _green : _grey),
                  selected: _waterAvailable,
                  onSelected: (val) => setState(() => _waterAvailable = val),
                  selectedColor: _greenLight,
                  backgroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _waterAvailable ? _green : _border)),
                  labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _waterAvailable ? FontWeight.w600 : FontWeight.w500, color: _waterAvailable ? _green : _navy),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  // ==========================================================================
  // 2. COMMERCIAL OFFICE SPECIFICATIONS
  // ==========================================================================
  Widget _buildCommercialOfficeSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('Fitout Status:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          children: _officeFitoutOptions.map((fitout) {
            final isSel = _officeFitout == fitout;
            return ChoiceChip(
              label: Text(fitout),
              selected: isSel,
              onSelected: (_) => setState(() => _officeFitout = fitout),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
                side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1),
              ),
              labelStyle: GoogleFonts.poppins(
                fontSize: 11.5.sp,
                fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                color: isSel ? _green : _navy,
              ),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Workstations / Seats'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _officeWorkstationsCtrl,
                    hint: 'e.g. 25',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.table_restaurant_outlined,
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Private Cabins'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _officeCabinsCtrl,
                    hint: 'e.g. 3',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.meeting_room_outlined,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Pantry'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _pantryType,
                    items: _pantryTypeOptions,
                    onChanged: (v) => setState(() => _pantryType = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Washrooms'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _officeWashrooms,
                    items: _officeWashroomOptions,
                    onChanged: (v) => setState(() => _officeWashrooms = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Floor No in Building'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _floor,
                    items: ['Basement', 'Ground', '1', '2', '3', '4', '5', '6', '7', '8+'],
                    onChanged: (v) => setState(() => _floor = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Total Floors in Complex'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _totalFloorsCtrl,
                    hint: 'e.g. 12',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.layers_outlined,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Meeting / Conference Room:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            ChoiceChip(
              label: const Text('Available'),
              selected: _hasMeetingRooms,
              onSelected: (val) => setState(() => _hasMeetingRooms = true),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _hasMeetingRooms ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _hasMeetingRooms ? FontWeight.w600 : FontWeight.w500, color: _hasMeetingRooms ? _green : _navy),
            ),
            ChoiceChip(
              label: const Text('Not Available'),
              selected: !_hasMeetingRooms,
              onSelected: (val) => setState(() => _hasMeetingRooms = false),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: !_hasMeetingRooms ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: !_hasMeetingRooms ? FontWeight.w600 : FontWeight.w500, color: !_hasMeetingRooms ? _green : _navy),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Facing Direction'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _plotFacing,
                    items: _facingOptions,
                    onChanged: (v) => setState(() => _plotFacing = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Parking Slots'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _parkingOptions.contains(_parking) ? _parking : '1',
                    items: _parkingOptions,
                    onChanged: (v) => setState(() => _parking = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (_selectedPropertyType.toLowerCase().contains('co-working') ||
            _selectedPropertyType.toLowerCase().contains('coworking')) ...[
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: [
              FilterChip(
                label: const Text('High-speed Wi-Fi'),
                avatar: Icon(Icons.wifi_rounded, size: 16.sp, color: _wifiAvailable ? _green : _grey),
                selected: _wifiAvailable,
                onSelected: (val) => setState(() => _wifiAvailable = val),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _wifiAvailable ? _green : _border)),
                labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _wifiAvailable ? FontWeight.w600 : FontWeight.w500, color: _wifiAvailable ? _green : _navy),
              ),
              FilterChip(
                label: const Text('24×7 Access'),
                avatar: Icon(Icons.schedule_rounded, size: 16.sp, color: _access24x7 ? _green : _grey),
                selected: _access24x7,
                onSelected: (val) => setState(() => _access24x7 = val),
                selectedColor: _greenLight,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _access24x7 ? _green : _border)),
                labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _access24x7 ? FontWeight.w600 : FontWeight.w500, color: _access24x7 ? _green : _navy),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // ==========================================================================
  // 3. COMMERCIAL RETAIL / SHOP / SHOWROOM SPECIFICATIONS
  // ==========================================================================
  Widget _buildCommercialRetailSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Frontage / Facade (ft)', required: true),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _retailFrontageCtrl,
                    hint: 'e.g. 20 ft',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.storefront_outlined,
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Floor in Complex'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _retailFloorLocation,
                    items: _retailFloorOptions,
                    onChanged: (v) => setState(() => _retailFloorLocation = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Suitable For Business Types:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: _retailSuitableForOptions.map((biz) {
            final isSel = _retailSuitableFor.contains(biz);
            return FilterChip(
              label: Text(biz),
              selected: isSel,
              onSelected: (val) {
                setState(() {
                  if (val) {
                    _retailSuitableFor.add(biz);
                  } else {
                    _retailSuitableFor.remove(biz);
                  }
                });
              },
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: isSel ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: isSel ? FontWeight.w600 : FontWeight.w500, color: isSel ? _green : _navy),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Washrooms'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _retailWashrooms,
                    items: _retailWashroomOptions,
                    onChanged: (v) => setState(() => _retailWashrooms = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Customer Parking'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _retailCustomerParking,
                    items: _retailParkingOptions,
                    onChanged: (v) => setState(() => _retailCustomerParking = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Road Width (ft)'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _plotRoadWidthCtrl,
                    hint: 'e.g. 30',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.add_road_rounded,
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            if (_selectedPropertyType.toLowerCase().contains('showroom'))
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Ceiling Height (ft)'),
                    SizedBox(height: 6.h),
                    _textField(
                      controller: _warehouseCeilingHeightCtrl,
                      hint: 'e.g. 14',
                      keyboardType: TextInputType.number,
                      prefixIcon: Icons.height_rounded,
                    ),
                  ],
                ),
              )
            else
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _label('Furnishing'),
                    SizedBox(height: 6.h),
                    _dropdown(
                      value: _furnishingStatuses.contains(_furnishing) ? _furnishing : 'Unfurnished',
                      items: _furnishingStatuses,
                      onChanged: (v) => setState(() => _furnishing = v),
                    ),
                  ],
                ),
              ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Facing Direction'),
        SizedBox(height: 6.h),
        _dropdown(
          value: _plotFacing,
          items: _facingOptions,
          onChanged: (v) => setState(() => _plotFacing = v),
        ),
      ],
    );
  }

  // ==========================================================================
  // 4. WAREHOUSE / INDUSTRIAL SHED SPECIFICATIONS
  // ==========================================================================
  Widget _buildWarehouseSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Clear Ceiling Height (ft)'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _warehouseCeilingHeightCtrl,
                    hint: 'e.g. 25',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.height_rounded,
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Loading Bays'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _warehouseLoadingDocksCtrl,
                    hint: 'e.g. 2',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.warehouse_outlined,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Flooring Type'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: ['VDF / Trimix', 'RCC Flooring', 'Epoxy Flooring', 'Heavy Duty'].contains(_warehouseFlooring)
                        ? _warehouseFlooring
                        : 'VDF / Trimix',
                    items: const ['VDF / Trimix', 'RCC Flooring', 'Epoxy Flooring', 'Heavy Duty'],
                    onChanged: (v) => setState(() => _warehouseFlooring = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Power Supply Capacity'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _warehousePowerLoadCtrl,
                    hint: 'e.g. 50 kW / 3-Phase',
                    prefixIcon: Icons.bolt_outlined,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Wrap(
          spacing: 8.w,
          children: [
            FilterChip(
              label: const Text('Truck / Container Access'),
              avatar: Icon(Icons.local_shipping_outlined, size: 16.sp, color: _truckContainerAccess ? _green : _grey),
              selected: _truckContainerAccess,
              onSelected: (val) => setState(() => _truckContainerAccess = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _truckContainerAccess ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _truckContainerAccess ? FontWeight.w600 : FontWeight.w500, color: _truckContainerAccess ? _green : _navy),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Facing Direction'),
        SizedBox(height: 6.h),
        _dropdown(
          value: _plotFacing,
          items: _facingOptions,
          onChanged: (v) => setState(() => _plotFacing = v),
        ),
      ],
    );
  }

  // ==========================================================================
  // 5. RESIDENTIAL VILLA / INDEPENDENT HOUSE SPECIFICATIONS
  // ==========================================================================
  Widget _buildVillaSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('BHK Configuration', required: true),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: ['2 BHK', '3 BHK', '4 BHK', '5 BHK', '6 BHK', '6+ BHK'].map((bhk) {
            final isSel = _selectedBhk == bhk;
            return ChoiceChip(
              label: Text(bhk),
              selected: isSel,
              onSelected: (_) => setState(() => _selectedBhk = bhk),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r), side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: isSel ? _green : _navy),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Bathrooms'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _bathrooms,
                    items: ['1', '2', '3', '4', '5+'],
                    onChanged: (v) => setState(() => _bathrooms = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Balconies'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _balconies,
                    items: ['0', '1', '2', '3', '4+'],
                    onChanged: (v) => setState(() => _balconies = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Floors Constructed:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          children: _villaFloorsOptions.map((opt) {
            final isSel = _villaFloorsConstructed == opt;
            return ChoiceChip(
              label: Text(opt),
              selected: isSel,
              onSelected: (_) => setState(() => _villaFloorsConstructed = opt),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r), side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: isSel ? _green : _navy),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        _label('Car Porch / Parking inside Compound:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          children: _carPorchOptions.map((opt) {
            final isSel = _carPorchCapacity == opt;
            return ChoiceChip(
              label: Text(opt),
              selected: isSel,
              onSelected: (_) => setState(() => _carPorchCapacity = opt),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r), side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: isSel ? _green : _navy),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        _label('Villa Highlights:'),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: [
            FilterChip(
              label: const Text('Private Garden'),
              avatar: Icon(Icons.park_outlined, size: 16.sp, color: _hasPrivateGarden ? _green : _grey),
              selected: _hasPrivateGarden,
              onSelected: (val) => setState(() => _hasPrivateGarden = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _hasPrivateGarden ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _hasPrivateGarden ? FontWeight.w600 : FontWeight.w500, color: _hasPrivateGarden ? _green : _navy),
            ),
            FilterChip(
              label: const Text('Private Terrace'),
              avatar: Icon(Icons.deck_outlined, size: 16.sp, color: _hasPrivateTerrace ? _green : _grey),
              selected: _hasPrivateTerrace,
              onSelected: (val) => setState(() => _hasPrivateTerrace = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _hasPrivateTerrace ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _hasPrivateTerrace ? FontWeight.w600 : FontWeight.w500, color: _hasPrivateTerrace ? _green : _navy),
            ),
            FilterChip(
              label: const Text('Servant Room'),
              avatar: Icon(Icons.room_service_outlined, size: 16.sp, color: _hasServantRoom ? _green : _grey),
              selected: _hasServantRoom,
              onSelected: (val) => setState(() => _hasServantRoom = val),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r), side: BorderSide(color: _hasServantRoom ? _green : _border)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: _hasServantRoom ? FontWeight.w600 : FontWeight.w500, color: _hasServantRoom ? _green : _navy),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        _label('Facing Direction'),
        SizedBox(height: 6.h),
        _dropdown(
          value: _plotFacing,
          items: _facingOptions,
          onChanged: (v) => setState(() => _plotFacing = v),
        ),
      ],
    );
  }

  // ==========================================================================
  // 6. RESIDENTIAL APARTMENT SPECIFICATIONS
  // ==========================================================================
  Widget _buildApartmentSpecs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('BHK Configuration', required: true),
        SizedBox(height: 8.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 8.h,
          children: _bhkList.map((bhk) {
            final isSel = _selectedBhk == bhk;
            return ChoiceChip(
              label: Text(bhk),
              selected: isSel,
              onSelected: (_) => setState(() => _selectedBhk = bhk),
              selectedColor: _greenLight,
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r), side: BorderSide(color: isSel ? _green : _border, width: isSel ? 1.5 : 1)),
              labelStyle: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: isSel ? _green : _navy),
            );
          }).toList(),
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Bathrooms'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _bathrooms,
                    items: ['1', '2', '3', '4', '5+'],
                    onChanged: (v) => setState(() => _bathrooms = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Balconies'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _balconies,
                    items: ['0', '1', '2', '3', '4+'],
                    onChanged: (v) => setState(() => _balconies = v),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Floor No of Flat'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _floor,
                    items: ['Basement', 'Ground', '1', '2', '3', '4', '5', '6', '7', '8', '9', '10+'],
                    onChanged: (v) => setState(() => _floor = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Total Floors in Tower'),
                  SizedBox(height: 6.h),
                  _textField(
                    controller: _totalFloorsCtrl,
                    hint: 'e.g. 14',
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.apartment_rounded,
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 14.h),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Facing Direction'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _plotFacing,
                    items: _facingOptions,
                    onChanged: (v) => setState(() => _plotFacing = v),
                  ),
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Parking'),
                  SizedBox(height: 6.h),
                  _dropdown(
                    value: _parkingOptions.contains(_parking) ? _parking : '1',
                    items: _parkingOptions,
                    onChanged: (v) => setState(() => _parking = v),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================================================
  // FURNISHING DETAILS MODAL PANEL
  // ==========================================================================
  void _openFurnishingDetailsPanel() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20.r))),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              padding: EdgeInsets.all(18.r),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Furnishing Details',
                        style: GoogleFonts.poppins(fontSize: 16.sp, fontWeight: FontWeight.w700, color: _navy),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  Text(
                    'Select items and configure quantities:',
                    style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _grey),
                  ),
                  SizedBox(height: 12.h),

                  // Scrollable Items list
                  Expanded(
                    child: ListView(
                      children: [
                        ..._furnishingItemsList.map((item) {
                          final qty = _furnishingQuantities[item] ?? 0;
                          return Container(
                            margin: EdgeInsets.only(bottom: 8.h),
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: qty > 0 ? _greenLight.withValues(alpha: 0.4) : _bgGrey,
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(color: qty > 0 ? _green : _border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  item,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12.5.sp,
                                    fontWeight: qty > 0 ? FontWeight.w600 : FontWeight.w500,
                                    color: _navy,
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      color: qty > 0 ? _green : _grey,
                                      onPressed: qty > 0
                                          ? () {
                                              setModalState(() => _furnishingQuantities[item] = qty - 1);
                                              setState(() {});
                                            }
                                          : null,
                                    ),
                                    Text(
                                      '$qty',
                                      style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      color: _green,
                                      onPressed: () {
                                        setModalState(() => _furnishingQuantities[item] = qty + 1);
                                        setState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),

                        // Custom Items Added
                        ..._customFurnishingItems.map((cItem) {
                          return Container(
                            margin: EdgeInsets.only(bottom: 8.h),
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: _greenLight.withValues(alpha: 0.4),
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(color: _green),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  cItem.name,
                                  style: GoogleFonts.poppins(fontSize: 12.5.sp, fontWeight: FontWeight.w600, color: _navy),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.remove_circle_outline),
                                      color: _green,
                                      onPressed: () {
                                        setModalState(() {
                                          if (cItem.quantity > 1) {
                                            cItem.quantity--;
                                          } else {
                                            _customFurnishingItems.remove(cItem);
                                          }
                                        });
                                        setState(() {});
                                      },
                                    ),
                                    Text('${cItem.quantity}',
                                        style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy)),
                                    IconButton(
                                      icon: const Icon(Icons.add_circle_outline),
                                      color: _green,
                                      onPressed: () {
                                        setModalState(() => cItem.quantity++);
                                        setState(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),

                        // Add More Custom Item
                        TextButton.icon(
                          onPressed: () => _showAddCustomItemDialog(setModalState),
                          icon: Icon(Icons.add_rounded, color: _green, size: 18.sp),
                          label: Text(
                            '+ Add More Furnishing Item',
                            style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bottom Action Buttons: Reset All and Save
                  SizedBox(height: 10.h),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setModalState(() {
                              _furnishingQuantities.updateAll((key, val) => 0);
                              _customFurnishingItems.clear();
                            });
                            setState(() {});
                          },
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.red),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                          ),
                          child: Text('Reset All',
                              style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Colors.red)),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            setState(() {});
                            AppToast.showSuccess('Furnishing items saved.');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _green,
                            elevation: 0,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                          ),
                          child: Text('Save Furnishing',
                              style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _showAddCustomItemDialog(StateSetter setModalState) {
    final nameCtrl = TextEditingController();
    int qty = 1;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
          title: Text('Add Custom Item', style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w700, color: _navy)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(hintText: 'Item Name (e.g. Study Table)'),
              ),
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Quantity:', style: GoogleFonts.poppins(fontSize: 12.sp, color: _navy)),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: qty > 1 ? () => setDialogState(() => qty--) : null,
                      ),
                      Text('$qty', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () => setDialogState(() => qty++),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('Cancel', style: GoogleFonts.poppins(color: _grey)),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isNotEmpty) {
                  setModalState(() {
                    _customFurnishingItems.add(CustomFurnishingItem(name, qty));
                  });
                  setState(() {});
                  Navigator.pop(ctx);
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: _green),
              child: Text('Add', style: GoogleFonts.poppins(color: Colors.white)),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // STEP 5: MEDIA & HIGHLIGHTS
  // ==========================================================================
  Widget _buildStep5Media() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Media & Highlights'),
        _subtitle('Upload property photos (minimum 1 required) and walkthrough video.'),
        SizedBox(height: 16.h),

        // Photo Upload Box (Dotted Border)
        _label('Property Photos (At least 1 required)', required: true),
        SizedBox(height: 8.h),
        InkWell(
          onTap: _pickImages,
          borderRadius: BorderRadius.circular(16.r),
          child: AppDottedBorder(
            radius: 16.r,
            color: _green,
            backgroundColor: _greenLight.withValues(alpha: 0.25),
            padding: EdgeInsets.symmetric(vertical: 24.h),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  Icon(Icons.add_photo_alternate_outlined, color: _green, size: 36.sp),
                  SizedBox(height: 8.h),
                  Text('Click to Upload Images', style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w600, color: _green)),
                  Text('JPG, PNG supported • First photo is cover', style: GoogleFonts.poppins(fontSize: 10.5.sp, color: _grey)),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 12.h),

        // Photos Preview List
        if (_photos.isNotEmpty) ...[
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: _photos.asMap().entries.map((entry) {
              final idx = entry.key;
              final file = entry.value;
              return Stack(
                children: [
                  Container(
                    width: 90.w,
                    height: 90.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10.r),
                      image: DecorationImage(image: FileImage(file), fit: BoxFit.cover),
                    ),
                  ),
                  if (idx == 0)
                    Positioned(
                      bottom: 4.h,
                      left: 4.w,
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(color: _green, borderRadius: BorderRadius.circular(4.r)),
                        child: Text('Cover', style: GoogleFonts.poppins(fontSize: 8.sp, color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  Positioned(
                    top: 4.h,
                    right: 4.w,
                    child: InkWell(
                      onTap: () => setState(() => _photos.removeAt(idx)),
                      child: Container(
                        padding: EdgeInsets.all(3.r),
                        decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                        child: Icon(Icons.close, color: Colors.white, size: 14.sp),
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
          SizedBox(height: 16.h),
        ],

        // Video Upload Box (Dotted Border)
        _label('Walkthrough Video (Optional)'),
        SizedBox(height: 8.h),
        InkWell(
          onTap: _pickVideo,
          borderRadius: BorderRadius.circular(16.r),
          child: AppDottedBorder(
            radius: 16.r,
            color: const Color(0xFF94A3B8),
            backgroundColor: _bgGrey,
            padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 16.w),
            child: SizedBox(
              width: double.infinity,
              child: Row(
                children: [
                  Icon(Icons.video_library_outlined, color: _navy, size: 24.sp),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _videoName ?? 'Upload Video Walkthrough',
                          style: GoogleFonts.poppins(fontSize: 12.5.sp, fontWeight: FontWeight.w600, color: _navy),
                        ),
                        Text('MP4, MOV up to 70 MB', style: GoogleFonts.poppins(fontSize: 10.5.sp, color: _grey)),
                      ],
                    ),
                  ),
                  if (_video != null)
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => setState(() {
                        _video = null;
                        _videoName = null;
                      }),
                    )
                  else
                    Text('Browse', style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green)),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 18.h),

        // Property Documents (Optional - PDF & Image)
        _label('Property Documents (Registry / Sale Deed / Tax Receipt)', required: false),
        SizedBox(height: 4.h),
        Text(
          'Optional: Upload property documents (PDF or Image) for faster verification. You can also upload later.',
          style: GoogleFonts.poppins(fontSize: 11.sp, color: _grey),
        ),
        SizedBox(height: 8.h),
        InkWell(
          onTap: _pickDocuments,
          borderRadius: BorderRadius.circular(16.r),
          child: AppDottedBorder(
            radius: 16.r,
            color: const Color(0xFF2563EB),
            backgroundColor: const Color(0xFFEDF5FF),
            padding: EdgeInsets.symmetric(vertical: 18.h, horizontal: 16.w),
            child: SizedBox(
              width: double.infinity,
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(10.r),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(Icons.upload_file_rounded, color: const Color(0xFF2563EB), size: 24.sp),
                  ),
                  SizedBox(width: 14.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upload Property Documents',
                          style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w600, color: const Color(0xFF2563EB)),
                        ),
                        Text('PDF, JPG, PNG supported • Optional', style: GoogleFonts.poppins(fontSize: 10.5.sp, color: _grey)),
                      ],
                    ),
                  ),
                  Text('Browse', style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: const Color(0xFF2563EB))),
                ],
              ),
            ),
          ),
        ),
        if (_documents.isNotEmpty) ...[
          SizedBox(height: 12.h),
          Column(
            children: _documents.asMap().entries.map((entry) {
              final idx = entry.key;
              final doc = entry.value;
              final fileName = doc.path.split(Platform.pathSeparator).last;
              final isPdf = fileName.toLowerCase().endsWith('.pdf');
              return Container(
                margin: EdgeInsets.only(bottom: 8.h),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: _border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.r),
                      decoration: BoxDecoration(
                        color: isPdf ? const Color(0xFFFFEBEE) : const Color(0xFFEAF7F1),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Icon(
                        isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                        color: isPdf ? Colors.red.shade700 : _green,
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy)),
                          Text(isPdf ? 'PDF Document' : 'Image Document', style: GoogleFonts.poppins(fontSize: 10.sp, color: _grey)),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete_outline_rounded, color: Colors.red.shade400, size: 20.sp),
                      onPressed: () => setState(() => _documents.removeAt(idx)),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 4.h),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _pickDocuments,
              icon: Icon(Icons.add_rounded, size: 16.sp, color: const Color(0xFF2563EB)),
              label: Text('+ Add Another Document', style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: const Color(0xFF2563EB))),
            ),
          ),
        ],
        SizedBox(height: 18.h),

        // Generate with Niwas AI Card
        Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF063B30), Color(0xFF0A5C4A), Color(0xFF0F766E)],
            ),
            borderRadius: BorderRadius.circular(16.r),
            boxShadow: [
              BoxShadow(
                color: _green.withValues(alpha: 0.2),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: const Color(0xFF7FE0C8), size: 16.sp),
                        SizedBox(width: 6.w),
                        Text(
                          'Generate with Niwas AI',
                          style: GoogleFonts.poppins(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 3.h),
                    Text(
                      'Auto-writes clean title & description from your confirmed property details.',
                      style: GoogleFonts.poppins(
                        fontSize: 10.5.sp,
                        color: Colors.white.withValues(alpha: 0.85),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 10.w),
              ElevatedButton(
                onPressed: _onGenerateWithNiwasAi,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF063B30),
                  elevation: 0,
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 9.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                ),
                child: Text(
                  'Generate',
                  style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 16.h),

        // Optional Property Highlights
        _label('Property Title (Optional custom title)'),
        SizedBox(height: 6.h),
        _textField(
          controller: _titleCtrl,
          hint: 'e.g. Sun-facing Luxury 3 BHK with Private Terrace',
        ),
        SizedBox(height: 14.h),

        _label('Description / Highlights'),
        SizedBox(height: 6.h),
        _textField(
          controller: _descCtrl,
          hint: 'Highlight key features, connectivity, nearby schools, parks...',
          maxLines: 4,
        ),
        SizedBox(height: 14.h),

        _label('RERA Registration Number (If applicable)'),
        SizedBox(height: 6.h),
        _textField(
          controller: _reraCtrl,
          hint: 'e.g. HRERA-PKL-01-2023',
        ),
      ],
    );
  }

  Future<void> _onGenerateWithNiwasAi() async {
    final hasExisting =
        _titleCtrl.text.trim().isNotEmpty || _descCtrl.text.trim().isNotEmpty;
    if (hasExisting) {
      final confirmed = await showCupertinoDialog<bool>(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Replace existing text?'),
          content: const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'You already have a title or description. Do you want Niwas AI to replace it with a freshly generated version?',
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: Color(0xFF64748B))),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text(
                'Replace',
                style: TextStyle(color: Color(0xFF0A5C4A), fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    final primaryAreaRow = _areaRows.firstWhere(
      (r) => r.isPrimary,
      orElse: () => _areaRows.first,
    );
    final areaVal = double.tryParse(primaryAreaRow.sizeCtrl.text.trim());
    final priceVal = double.tryParse(_priceCtrl.text.trim());
    final maintVal = double.tryParse(_maintenanceCtrl.text.trim());
    final plotDims = _plotFrontWidthCtrl.text.trim().isNotEmpty &&
            _plotDepthLengthCtrl.text.trim().isNotEmpty
        ? '${_plotFrontWidthCtrl.text.trim()} x ${_plotDepthLengthCtrl.text.trim()} ft'
        : null;

    final res = PropertyAiDescriptionHelper.generate(
      listingType: _listingType,
      buildingType: _buildingType,
      propertyType: _selectedPropertyType,
      city: _city,
      locality: _localityCtrl.text.trim(),
      areaValue: areaVal,
      areaType: primaryAreaRow.type,
      areaUnit: primaryAreaRow.unit,
      bhk: _selectedBhk,
      bathrooms: _bathrooms,
      balconies: _balconies,
      floor: _isCommercialOffice ? _floor : (_isCommercialRetail ? _retailFloorLocation : _floor),
      totalFloors: _isVilla ? _villaFloorsConstructed : _totalFloorsCtrl.text.trim(),
      facing: _plotFacing,
      furnishing: _isCommercialOffice ? _officeFitout : _furnishing,
      priceAmount: priceVal,
      rentalFrequency: _rentalPaymentFrequency,
      maintenanceAmount: maintVal,
      maintenanceIncluded: _maintenanceIncludedInPrice,
      securityDepositType: _securityDepositType,
      securityDepositAmount: _calculateSecurityDeposit(),
      availability: _availableFrom,
      possessionStatus: _possessionStatus,
      negotiable: _selectedPriceAdvantages.any((e) => e.toLowerCase().contains('negotiable')),
      dimensions: plotDims,
      roadWidth: _plotRoadWidthCtrl.text.trim(),
      cornerPlot: _isCornerPlot,
      workstations: _officeWorkstationsCtrl.text.trim(),
      cabins: _officeCabinsCtrl.text.trim(),
      pantryType: _pantryType,
      washrooms: _isCommercialOffice ? _officeWashrooms : _retailWashrooms,
      frontage: _retailFrontageCtrl.text.trim(),
      ceilingHeight: _warehouseCeilingHeightCtrl.text.trim(),
      truckAccess: _truckContainerAccess ? 'Truck/Container' : null,
      loadingDocks: _warehouseLoadingDocksCtrl.text.trim(),
      powerLoad: _warehousePowerLoadCtrl.text.trim(),
      pgAvailableFor: _pgAvailableFor,
      pgRoomType: _pgRoomType,
      pgFoodIncluded: _pgFoodCharges == 'Yes',
      privateGarden: _hasPrivateGarden,
      privateTerrace: _hasPrivateTerrace,
      carPorch: _carPorchCapacity,
    );

    setState(() {
      _titleCtrl.text = res.title;
      _descCtrl.text = res.description;
    });
    AppToast.showSuccess('Title & description generated with Niwas AI!');
  }

  Future<void> _pickImages() async {
    if (!mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add Property Photos',
                style: GoogleFonts.poppins(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w700,
                  color: _navy,
                ),
              ),
              SizedBox(height: 12.h),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: _greenLight,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(Icons.camera_alt_rounded, color: _green, size: 22.sp),
                ),
                title: Text(
                  'Take Photo',
                  style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w600, color: _navy),
                ),
                subtitle: Text(
                  'Capture a new photo using your camera',
                  style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _grey),
                ),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              Divider(height: 8.h, color: const Color(0xFFE2E8F0)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: _greenLight,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(Icons.photo_library_rounded, color: _green, size: 22.sp),
                ),
                title: Text(
                  'Choose from Gallery',
                  style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w600, color: _navy),
                ),
                subtitle: Text(
                  'Select one or multiple photos from gallery',
                  style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _grey),
                ),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
            ],
          ),
        ),
      ),
    );

    if (choice == 'camera') {
      await _pickFromCamera();
    } else if (choice == 'gallery') {
      await _pickFromGallery();
    }
  }

  Future<void> _pickFromCamera() async {
    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (photo != null && mounted) {
        setState(() => _photos.add(File(photo.path)));
      }
    } catch (_) {
      AppToast.showError('Could not open camera.');
    }
  }

  Future<void> _pickFromGallery() async {
    try {
      final List<XFile> picked = await _imagePicker.pickMultiImage(
        imageQuality: 80,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (picked.isNotEmpty && mounted) {
        setState(() {
          for (final xf in picked) {
            _photos.add(File(xf.path));
          }
        });
      }
    } catch (_) {
      AppToast.showError('Could not open gallery.');
    }
  }

  Future<void> _pickVideo() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.video);
      if (result != null && result.files.single.path != null) {
        final f = File(result.files.single.path!);
        final size = await f.length();
        if (size > 70 * 1024 * 1024) {
          AppToast.showError('Video file exceeds 70 MB limit.');
          return;
        }
        setState(() {
          _video = f;
          _videoName = result.files.single.name;
        });
      }
    } catch (_) {}
  }

  // ==========================================================================
  // STEP 6: REVIEW & SUBMIT
  // ==========================================================================
  Widget _buildStep6Review() {
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    final primaryArea = _areaRows.firstWhere((r) => r.isPrimary, orElse: () => _areaRows.first);
    final areaValStr = primaryArea.sizeCtrl.text.trim().isNotEmpty ? primaryArea.sizeCtrl.text.trim() : '0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title('Review Listing Details'),
        _subtitle('Verify your property listing photos, specs, amenities and documents.'),
        SizedBox(height: 16.h),

        // 1. Photos Carousel / Image Slider (Airbnb Style)
        if (_photos.isNotEmpty) ...[
          Container(
            height: 220.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16.r),
              child: Stack(
                children: [
                  PageView.builder(
                    itemCount: _photos.length,
                    onPageChanged: (idx) => setState(() => _previewImageIndex = idx),
                    itemBuilder: (ctx, idx) {
                      return Image.file(
                        _photos[idx],
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                      );
                    },
                  ),
                  // Gradient Overlay at bottom for dots
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 50.h,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.5),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Top Left Badge: Guest Favourite / Verified
                  Positioned(
                    top: 12.h,
                    left: 12.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.workspace_premium_rounded, color: const Color(0xFFD9961F), size: 14.sp),
                          SizedBox(width: 4.w),
                          Text(
                            'Featured Listing',
                            style: GoogleFonts.poppins(
                              fontSize: 10.5.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF0F2544),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Top Right Badge: Image Counter
                  Positioned(
                    top: 12.h,
                    right: 12.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        '${_previewImageIndex + 1} / ${_photos.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 10.5.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  // Bottom Center: Dots Indicator
                  if (_photos.length > 1)
                    Positioned(
                      bottom: 10.h,
                      left: 0,
                      right: 0,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(_photos.length, (i) {
                          final isSel = _previewImageIndex == i;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: EdgeInsets.symmetric(horizontal: 2.5.w),
                            width: isSel ? 16.w : 6.w,
                            height: 6.h,
                            decoration: BoxDecoration(
                              color: isSel ? Colors.white : Colors.white.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(3.r),
                            ),
                          );
                        }),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: 14.h),
        ],

        // 2. 4-Column Specs Card (Matching Property Card Design)
        Container(
          padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 10.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: const Color(0xFFE2E8F0)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: _buildReviewSpecs(primaryArea, areaValStr),
          ),
        ),
        SizedBox(height: 14.h),

        // 3. Main Details & Pricing Card
        Container(
          padding: EdgeInsets.all(16.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(color: _greenLight, borderRadius: BorderRadius.circular(8.r)),
                    child: Text('$_listingType • $_buildingType',
                        style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w700, color: _green)),
                  ),
                  Text(_selectedPropertyType,
                      style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy)),
                ],
              ),
              SizedBox(height: 12.h),

              Text(
                _titleCtrl.text.trim().isNotEmpty
                    ? _titleCtrl.text.trim()
                    : (_isApartment || _isVilla
                        ? '$_selectedBhk $_selectedPropertyType in ${_localityCtrl.text.trim()}'
                        : '$_selectedPropertyType in ${_localityCtrl.text.trim()}'),
                style: GoogleFonts.poppins(fontSize: 16.sp, fontWeight: FontWeight.w700, color: _navy),
              ),
              SizedBox(height: 6.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.location_on_rounded, size: 15.sp, color: _green),
                  SizedBox(width: 4.w),
                  Expanded(
                    child: Text(
                      '${_addressCtrl.text.trim().isNotEmpty ? '${_addressCtrl.text.trim()}, ' : ''}${_localityCtrl.text.trim()}, $_city${_stateCtrl.text.trim().isNotEmpty ? ', ${_stateCtrl.text.trim()}' : ''}${_pincodeCtrl.text.trim().isNotEmpty ? ' - ${_pincodeCtrl.text.trim()}' : ''}',
                      style: GoogleFonts.poppins(fontSize: 12.sp, color: _grey, height: 1.3),
                    ),
                  ),
                ],
              ),
              Divider(height: 24.h, color: _border),

              _reviewRow('Price / Rent:', _formatPricePreview(price)),
              if (_listingType == 'Sale') _reviewRow('Price Basis:', _priceBasis),
              if (_selectedPriceAdvantages.isNotEmpty)
                _reviewRow('Advantages:', _selectedPriceAdvantages.join(', ')),
              _reviewRow('Area:', '$areaValStr ${primaryArea.unit} (${primaryArea.type})'),

              // Category-Adaptive Review Rows:
              if (_isPlot) ...[
                if (_plotFrontWidthCtrl.text.isNotEmpty && _plotDepthLengthCtrl.text.isNotEmpty)
                  _reviewRow('Plot Dimensions:', '${_plotFrontWidthCtrl.text.trim()} x ${_plotDepthLengthCtrl.text.trim()} ft'),
                _reviewRow('Facing:', _plotFacing),
                if (_plotRoadWidthCtrl.text.isNotEmpty)
                  _reviewRow('Facing Road Width:', '${_plotRoadWidthCtrl.text.trim()} ft'),
                _reviewRow('Open Sides:', '$_openSides Side(s) Open'),
                _reviewRow('Construction Allowed:', _constructionAllowedFloors),
                if (_isCornerPlot) _reviewRow('Corner Plot:', 'Yes'),
                if (_hasBoundaryWall) _reviewRow('Boundary Wall:', 'Constructed'),
                if (_isGatedColony) _reviewRow('Township:', 'Gated Colony'),
              ],
              if (_isCommercialOffice) ...[
                _reviewRow('Facing:', _plotFacing),
                _reviewRow('Fitout Status:', _officeFitout),
                if (_officeWorkstationsCtrl.text.isNotEmpty)
                  _reviewRow('Workstations:', '${_officeWorkstationsCtrl.text.trim()} Seats'),
                if (_officeCabinsCtrl.text.isNotEmpty)
                  _reviewRow('Cabins:', _officeCabinsCtrl.text.trim()),
                _reviewRow('Pantry & Washrooms:', '$_pantryType Pantry • $_officeWashrooms Washrooms'),
                _reviewRow('Floor in Complex:', 'Floor $_floor of ${_totalFloorsCtrl.text.trim().isNotEmpty ? _totalFloorsCtrl.text.trim() : "-"}'),
              ],
              if (_isCommercialRetail) ...[
                _reviewRow('Facing:', _plotFacing),
                if (_retailFrontageCtrl.text.isNotEmpty)
                  _reviewRow('Main Road Frontage:', '${_retailFrontageCtrl.text.trim()} ft'),
                _reviewRow('Floor in Complex:', _retailFloorLocation),
                if (_retailSuitableFor.isNotEmpty)
                  _reviewRow('Suitable For:', _retailSuitableFor.join(', ')),
                _reviewRow('Customer Parking:', _retailCustomerParking),
                _reviewRow('Washrooms:', _retailWashrooms),
              ],
              if (_isWarehouse) ...[
                _reviewRow('Facing:', _plotFacing),
                if (_warehouseCeilingHeightCtrl.text.isNotEmpty)
                  _reviewRow('Ceiling Height:', '${_warehouseCeilingHeightCtrl.text.trim()} ft'),
                if (_warehouseLoadingDocksCtrl.text.isNotEmpty)
                  _reviewRow('Loading Docks:', _warehouseLoadingDocksCtrl.text.trim()),
                if (_warehousePowerLoadCtrl.text.isNotEmpty)
                  _reviewRow('Power Load:', _warehousePowerLoadCtrl.text.trim()),
                _reviewRow('Flooring:', _warehouseFlooring),
                _reviewRow('Truck Access:', _truckContainerAccess ? '32ft/40ft Trailer Accessible' : 'Light Vehicles Only'),
              ],
              if (_isVilla) ...[
                _reviewRow('Configuration:', _selectedBhk),
                _reviewRow('Facing:', _plotFacing),
                _reviewRow('Floors Constructed:', _villaFloorsConstructed),
                _reviewRow('Bathrooms & Balconies:', '$_bathrooms Baths • $_balconies Balconies'),
                _reviewRow('Car Porch:', _carPorchCapacity),
                _reviewRow('Furnishing:', _furnishing),
                if (_hasPrivateGarden) _reviewRow('Private Garden:', 'Yes'),
                if (_hasPrivateTerrace) _reviewRow('Private Terrace:', 'Yes'),
                if (_hasServantRoom) _reviewRow('Servant Room:', 'Yes'),
              ],
              if (_isApartment) ...[
                _reviewRow('Configuration:', _selectedBhk),
                _reviewRow('Facing:', _plotFacing),
                _reviewRow('Bathrooms & Balconies:', '$_bathrooms Baths • $_balconies Balconies'),
                _reviewRow('Floor Details:', 'Floor $_floor of ${_totalFloorsCtrl.text.trim().isNotEmpty ? _totalFloorsCtrl.text.trim() : "-"}'),
                _reviewRow('Furnishing:', _furnishing),
                if (_selectedAdditionalSpaces.isNotEmpty)
                  _reviewRow('Additional Spaces:', _selectedAdditionalSpaces.join(', ')),
              ],
              if (_listingType == 'Rent') ...[
                _reviewRow('Security Deposit:', _securityDepositType),
                _reviewRow('Available From:', _availableFrom),
              ],
              _reviewRow('Photos Uploaded:', '${_photos.length} photo(s)'),
              if (_video != null) _reviewRow('Video Walkthrough:', 'Included (1 video)'),
            ],
          ),
        ),
        SizedBox(height: 14.h),

        // 4. Amenities Preview Section
        if (_buildingType != 'Residential' && _selectedAmenities.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.r),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              border: Border.all(color: _border),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.stars_rounded, color: _green, size: 18.sp),
                    SizedBox(width: 8.w),
                    Text(
                      'Amenities & Features (${_selectedAmenities.length})',
                      style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w700, color: _navy),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 8.h,
                  children: _selectedAmenities.map((amenity) {
                    return Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: _greenLight,
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: _green.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.check_circle_rounded, color: _green, size: 13.sp),
                          SizedBox(width: 5.w),
                          Text(
                            amenity,
                            style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: _green),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          SizedBox(height: 14.h),
        ],

        // 5. Uploaded Documents Preview Section
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.r),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 3)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.verified_user_rounded, color: const Color(0xFF2563EB), size: 18.sp),
                  SizedBox(width: 8.w),
                  Text(
                    'Uploaded Documents (${_documents.length})',
                    style: GoogleFonts.poppins(fontSize: 14.sp, fontWeight: FontWeight.w700, color: _navy),
                  ),
                ],
              ),
              SizedBox(height: 10.h),
              if (_documents.isEmpty)
                Text('No documents uploaded yet.', style: GoogleFonts.poppins(fontSize: 12.sp, color: Colors.red))
              else
                Column(
                  children: _documents.map((doc) {
                    final fileName = doc.path.split(Platform.pathSeparator).last;
                    final isPdf = fileName.toLowerCase().endsWith('.pdf');
                    return Container(
                      margin: EdgeInsets.only(bottom: 6.h),
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                            color: isPdf ? Colors.red.shade700 : _green,
                            size: 18.sp,
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              fileName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.poppins(fontSize: 11.5.sp, fontWeight: FontWeight.w600, color: _navy),
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB).withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text('Attached', style: GoogleFonts.poppins(fontSize: 9.5.sp, fontWeight: FontWeight.w700, color: const Color(0xFF2563EB))),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
        SizedBox(height: 18.h),

        // Terms and conditions checkbox
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _agreeTerms,
          onChanged: (val) => setState(() => _agreeTerms = val ?? true),
          title: Text(
            'I confirm that all information provided is accurate and authentic as per DigiNiwas terms.',
            style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _navy),
          ),
          controlAffinity: ListTileControlAffinity.leading,
          activeColor: _green,
        ),
      ],
    );
  }

  List<Widget> _buildReviewSpecs(AreaDetailRow primaryArea, String areaValStr) {
    Widget divider() => Container(width: 1, height: 36.h, color: const Color(0xFFF1F5F9));

    if (_isPlot) {
      final dim = (_plotFrontWidthCtrl.text.isNotEmpty && _plotDepthLengthCtrl.text.isNotEmpty)
          ? '${_plotFrontWidthCtrl.text.trim()}×${_plotDepthLengthCtrl.text.trim()}'
          : 'Open';
      final road = _plotRoadWidthCtrl.text.isNotEmpty ? '${_plotRoadWidthCtrl.text.trim()} ft' : '$_openSides Side';

      return [
        _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF06B6D4), title: areaValStr, subtitle: primaryArea.unit),
        divider(),
        _specItem(icon: Icons.swap_horiz_rounded, iconColor: const Color(0xFF3B82F6), title: dim, subtitle: 'Dimensions'),
        divider(),
        _specItem(icon: Icons.explore_rounded, iconColor: const Color(0xFFF59E0B), title: _plotFacing, subtitle: 'Facing'),
        divider(),
        _specItem(icon: Icons.add_road_rounded, iconColor: const Color(0xFF10B981), title: road, subtitle: 'Road Access'),
      ];
    }

    if (_isCommercialOffice) {
      final seats = _officeWorkstationsCtrl.text.isNotEmpty ? '${_officeWorkstationsCtrl.text.trim()} Seats' : '-';
      final cabins = _officeCabinsCtrl.text.isNotEmpty ? _officeCabinsCtrl.text.trim() : '0';
      return [
        _specItem(icon: Icons.table_restaurant_rounded, iconColor: const Color(0xFF3B82F6), title: seats, subtitle: 'Workstations'),
        divider(),
        _specItem(icon: Icons.meeting_room_rounded, iconColor: const Color(0xFF06B6D4), title: cabins, subtitle: 'Cabins'),
        divider(),
        _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF64748B), title: areaValStr, subtitle: primaryArea.unit),
        divider(),
        _specItem(icon: Icons.business_center_rounded, iconColor: const Color(0xFFF59E0B), title: _officeFitout.split(' ').first, subtitle: 'Fitout'),
      ];
    }

    if (_isCommercialRetail) {
      final front = _retailFrontageCtrl.text.isNotEmpty ? '${_retailFrontageCtrl.text.trim()} ft' : '-';
      return [
        _specItem(icon: Icons.storefront_rounded, iconColor: const Color(0xFF3B82F6), title: front, subtitle: 'Frontage'),
        divider(),
        _specItem(icon: Icons.layers_rounded, iconColor: const Color(0xFF06B6D4), title: _retailFloorLocation.split(' ').first, subtitle: 'Floor'),
        divider(),
        _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF64748B), title: areaValStr, subtitle: primaryArea.unit),
        divider(),
        _specItem(icon: Icons.local_parking_rounded, iconColor: const Color(0xFF10B981), title: _retailCustomerParking.split(' ').first, subtitle: 'Parking'),
      ];
    }

    if (_isWarehouse) {
      final ht = _warehouseCeilingHeightCtrl.text.isNotEmpty ? '${_warehouseCeilingHeightCtrl.text.trim()} ft' : '-';
      final pwr = _warehousePowerLoadCtrl.text.isNotEmpty ? _warehousePowerLoadCtrl.text.trim().split(' ').first : '3-Phase';
      return [
        _specItem(icon: Icons.height_rounded, iconColor: const Color(0xFF3B82F6), title: ht, subtitle: 'Ceiling'),
        divider(),
        _specItem(icon: Icons.bolt_rounded, iconColor: const Color(0xFFF59E0B), title: pwr, subtitle: 'Power Load'),
        divider(),
        _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF64748B), title: areaValStr, subtitle: primaryArea.unit),
        divider(),
        _specItem(icon: Icons.local_shipping_rounded, iconColor: const Color(0xFF10B981), title: _truckContainerAccess ? 'Trailer' : 'Mini', subtitle: 'Access'),
      ];
    }

    if (_isVilla) {
      return [
        _specItem(icon: Icons.hotel_rounded, iconColor: const Color(0xFF3B82F6), title: _selectedBhk, subtitle: 'Bedrooms'),
        divider(),
        _specItem(icon: Icons.apartment_rounded, iconColor: const Color(0xFF06B6D4), title: _villaFloorsConstructed.split(' ').first, subtitle: 'Floors'),
        divider(),
        _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF64748B), title: areaValStr, subtitle: primaryArea.unit),
        divider(),
        _specItem(icon: Icons.directions_car_rounded, iconColor: const Color(0xFF10B981), title: _carPorchCapacity, subtitle: 'Car Porch'),
      ];
    }

    // Default Residential Apartment
    return [
      _specItem(icon: Icons.hotel_rounded, iconColor: const Color(0xFF3B82F6), title: _selectedBhk, subtitle: 'Bedrooms'),
      divider(),
      _specItem(icon: Icons.shower_rounded, iconColor: const Color(0xFF06B6D4), title: _bathrooms, subtitle: 'Bathrooms'),
      divider(),
      _specItem(icon: Icons.square_foot_rounded, iconColor: const Color(0xFF64748B), title: areaValStr, subtitle: primaryArea.unit),
      divider(),
      _specItem(icon: Icons.weekend_rounded, iconColor: const Color(0xFFF59E0B), title: _furnishing.contains('-') ? _furnishing.split('-').first : _furnishing, subtitle: 'Furnished'),
    ];
  }

  Widget _specItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 22.sp),
        SizedBox(height: 5.h),
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 13.5.sp,
            fontWeight: FontWeight.w700,
            color: _navy,
          ),
        ),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 10.5.sp,
            color: _grey,
          ),
        ),
      ],
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130.w,
            child: Text(label, style: GoogleFonts.poppins(fontSize: 12.sp, color: _grey)),
          ),
          Expanded(
            child: Text(value, style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy)),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // SUCCESS VIEW
  // ==========================================================================
  Widget _buildSuccessScreen() {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24.r),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(20.r),
                decoration: const BoxDecoration(color: _greenLight, shape: BoxShape.circle),
                child: Icon(Icons.check_circle_rounded, color: _green, size: 60.sp),
              ),
              SizedBox(height: 20.h),
              Text(
                'Listing Submitted!',
                style: GoogleFonts.poppins(fontSize: 20.sp, fontWeight: FontWeight.w700, color: _navy),
              ),
              SizedBox(height: 8.h),
              Text(
                'Your property has been successfully submitted and is under verification.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(fontSize: 13.sp, color: _grey, height: 1.4),
              ),
              if (_createdProperty != null && (_createdProperty!['title'] != null || _createdProperty!['_id'] != null)) ...[
                SizedBox(height: 8.h),
                Text(
                  (_createdProperty!['title'] ?? _createdProperty!['_id']).toString(),
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy),
                ),
              ],
              SizedBox(height: 30.h),
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _navigateToProperties,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _green,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  ),
                  child: Text(
                    'View My Listings',
                    style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // BOTTOM BAR
  // ==========================================================================
  Widget _buildBottomBar() {
    final isLast = _currentStep == _totalSteps - 1;
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8, offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 48.h,
                child: OutlinedButton.icon(
                  onPressed: () => _saveDraft(showToast: true, navigateBackOnSave: true),
                  icon: Icon(Icons.bookmark_border_rounded, size: 16.sp, color: _green),
                  label: Text('Save Draft',
                      style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _green)),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: _green, width: 1.2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              flex: 3,
              child: isLast
                  ? Obx(() {
                      final loading = _controller.isSubmittingProperty.value;
                      return SizedBox(
                        height: 48.h,
                        child: ElevatedButton(
                          onPressed: loading ? null : _submitListing,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _green,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                          ),
                          child: loading
                              ? SizedBox(
                                  width: 20.sp,
                                  height: 20.sp,
                                  child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Text('Submit Listing',
                                  style: GoogleFonts.poppins(
                                      fontSize: 13.sp, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                      );
                    })
                  : SizedBox(
                      height: 48.h,
                      child: ElevatedButton(
                        onPressed: _onNext,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _green,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text('Next',
                                style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: Colors.white)),
                            SizedBox(width: 6.w),
                            Icon(Icons.arrow_forward_rounded, size: 16.sp, color: Colors.white),
                          ],
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================================
  // SHARED UI HELPERS & COMPONENTS
  // ==========================================================================
  Widget _title(String text) {
    return Text(text, style: GoogleFonts.poppins(fontSize: 16.sp, fontWeight: FontWeight.w700, color: _navy));
  }

  Widget _subtitle(String text) {
    return Padding(
      padding: EdgeInsets.only(top: 2.h),
      child: Text(text, style: GoogleFonts.poppins(fontSize: 11.5.sp, color: _grey, height: 1.35)),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(text, style: GoogleFonts.poppins(fontSize: 13.sp, fontWeight: FontWeight.w700, color: _navy));
  }

  Widget _label(String text, {bool required = false}) {
    if (!required) {
      return Text(
        text,
        style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy),
      );
    }
    return Text.rich(
      TextSpan(
        text: text,
        style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.w600, color: _navy),
        children: [
          const TextSpan(text: ' '),
          TextSpan(
            text: '*',
            style: GoogleFonts.poppins(fontSize: 12.sp, fontWeight: FontWeight.bold, color: Colors.red),
          ),
        ],
      ),
    );
  }

  Widget _choiceButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.symmetric(vertical: 14.h),
        decoration: BoxDecoration(
          color: isSelected ? _greenLight : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: isSelected ? _green : _border, width: isSelected ? 1.8 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, color: isSelected ? _green : _grey, size: 22.sp),
            SizedBox(height: 6.h),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 13.sp,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? _green : _navy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    int? maxLength,
    IconData? prefixIcon,
    Widget? suffix,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      onChanged: onChanged,
      style: GoogleFonts.poppins(fontSize: 12.5.sp, color: _navy),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(fontSize: 12.sp, color: const Color(0xFF94A3B8)),
        prefixIcon: prefixIcon != null ? Icon(prefixIcon, color: _grey, size: 18.sp) : null,
        suffixIcon: suffix,
        counterText: '',
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r), borderSide: const BorderSide(color: _border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r), borderSide: const BorderSide(color: _border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10.r), borderSide: const BorderSide(color: _green, width: 1.5)),
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    final effectiveValue = items.contains(value) ? value : items.first;
    return Container(
      height: 48.h,
      padding: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: _border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: effectiveValue,
          isExpanded: true,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: _navy, size: 20.sp),
          style: GoogleFonts.poppins(fontSize: 12.sp, color: _navy),
          items: items.map((it) => DropdownMenuItem(value: it, child: Text(it))).toList(),
          onChanged: (val) {
            if (val != null) onChanged(val);
          },
        ),
      ),
    );
  }

  String _formatPricePreview(double price) {
    if (price <= 0) return '₹ 0';
    if (price >= 10000000) {
      return '₹ ${(price / 10000000).toStringAsFixed(2)} Cr';
    } else if (price >= 100000) {
      return '₹ ${(price / 100000).toStringAsFixed(2)} Lakh';
    } else {
      return '₹ ${price.toStringAsFixed(0)}';
    }
  }
}
