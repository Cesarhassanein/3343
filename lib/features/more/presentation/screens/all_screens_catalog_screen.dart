import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/wadiq_colors.dart';
import '../../../../core/theme/wadiq_typography.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../auth/presentation/screens/register_screen.dart';
import '../../../shell/presentation/screens/main_shell_screen.dart';
import '../../../shell/presentation/widgets/create_modal_sheet.dart';
import '../../../feed/presentation/screens/feed_screen.dart';
import '../../../feed/presentation/screens/post_detail_screen.dart';
import '../../../feed/presentation/screens/saved_posts_screen.dart';
import '../../../reels/presentation/screens/reels_screen.dart';
import '../../../reels/presentation/screens/reel_detail_screen.dart';
import '../../../creation/presentation/screens/tiktok_camera_screen.dart';
import '../../../creation/presentation/screens/media_edit_screen.dart';
import '../../../creation/presentation/screens/reel_publish_preview_screen.dart';
import '../../../creation/presentation/screens/facebook_post_composer_screen.dart';
import '../../../creation/presentation/screens/post_publish_settings_screen.dart';
import '../../../creation/presentation/screens/create_group_channel_screen.dart';
import '../../../creation/presentation/widgets/audience_selection_sheet.dart';
import '../../../chat/presentation/screens/chat_list_screen.dart';
import '../../../chat/presentation/screens/new_chat_screen.dart';
import '../../../chat/presentation/screens/chat_room_screen.dart';
import '../../../chat/presentation/screens/call_screen.dart';
import '../../../chat/presentation/screens/channel_info_screen.dart';
import '../../../chat/presentation/screens/channel_management_screen.dart';
import '../../../study/presentation/screens/study_screen.dart';
import '../../../study/presentation/screens/course_detail_screen.dart';
import '../../../study/presentation/screens/lesson_player_screen.dart';
import '../../../study/presentation/screens/ai_tutor_screen.dart';
import '../../../study/presentation/screens/how_to_study_screen.dart';

import '../../../search/presentation/screens/global_search_screen.dart';
import '../../../notifications/presentation/screens/notifications_screen.dart';
import '../../../profile/presentation/screens/user_profile_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../settings/presentation/screens/settings_screen.dart';
import '../../../settings/presentation/screens/chat_appearance_settings_screen.dart';
import '../../../settings/presentation/screens/chat_wallpaper_screen.dart';
import '../../../settings/presentation/screens/chat_color_theme_screen.dart';
import '../../../settings/presentation/screens/chat_folders_settings_screen.dart';
import '../../../settings/presentation/screens/create_chat_folder_screen.dart';
import '../../../settings/presentation/screens/reels_main_settings_screen.dart';
import '../../../settings/presentation/screens/reels_time_limit_screen.dart';
import '../../../settings/presentation/screens/reels_content_preferences_screen.dart';
import '../../../settings/presentation/screens/reels_interactions_settings_screen.dart';
import '../../../settings/presentation/screens/reels_activity_center_screen.dart';
import '../../../settings/presentation/screens/reels_advanced_management_screen.dart';
import '../../../../core/services/post_service.dart';
import '../../../../core/services/reel_service.dart';

class AllScreensCatalogScreen extends StatelessWidget {
  const AllScreensCatalogScreen({super.key});

  static final PostModel samplePost = PostModel(
    id: 'sample_1',
    authorName: 'د. أحمد علي',
    authorUsername: 'dr_ahmed',
    authorRole: 'أستاذ جامعي',
    content: 'أهلاً بكم في الفصل الدراسي الجديد! نناقش اليوم أساسيات الذكاء الاصطناعي وهندسة البرمجيات الحديثة 🎓✨',
    createdAt: DateTime.now().subtract(const Duration(hours: 2)),
    expiresAt: DateTime.now().add(const Duration(days: 10)),
    likesCount: 142,
    commentsCount: 28,
  );

  static final ReelModel sampleReel = ReelModel(
    id: 'sample_reel_1',
    creatorName: 'مريم الصالح',
    creatorUsername: 'mariam_cs',
    videoUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
    caption: 'كيف تذاكر بذكاء في 5 خطوات بسيطة؟ 📚✨ #دراسة #ودق #نصائح_دراسية',
    soundTitle: 'الصوت الأصلي • نصائح ودق',
    likesCount: 840,
    commentsCount: 95,
    createdAt: DateTime.now().subtract(const Duration(hours: 4)),
  );

  static List<Map<String, dynamic>> getCategories() {
    return [
      {
        'category': '1. قسم المصادقة والحساب (Auth)',
        'screens': [
          {'name': 'تسجيل الدخول (الوضع الليلي 🌙)', 'id': 'login', 'builder': () => const LoginScreen(initialDarkMode: true)},
          {'name': 'تسجيل الدخول (الوضع النهاري ☀️)', 'id': 'login_light', 'builder': () => const LoginScreen(initialDarkMode: false)},
          {'name': '2.1 إنشاء حساب - الخطوة 1: المعلومات (ليلي 🌙)', 'id': 'register_step1_dark', 'builder': () => const RegisterScreen(initialDarkMode: true, initialStep: 1)},
          {'name': '2.1 إنشاء حساب - الخطوة 1: المعلومات (نهاري ☀️)', 'id': 'register_step1_light', 'builder': () => const RegisterScreen(initialDarkMode: false, initialStep: 1)},
          {'name': '2.2 إنشاء حساب - الخطوة 2: نوع الحساب (ليلي 🌙)', 'id': 'register_step2_dark', 'builder': () => const RegisterScreen(initialDarkMode: true, initialStep: 2)},
          {'name': '2.2 إنشاء حساب - الخطوة 2: نوع الحساب (نهاري ☀️)', 'id': 'register_step2_light', 'builder': () => const RegisterScreen(initialDarkMode: false, initialStep: 2)},
          {'name': '2.3 إنشاء حساب - الخطوة 3: الصورة (ليلي 🌙)', 'id': 'register_step3_dark', 'builder': () => const RegisterScreen(initialDarkMode: true, initialStep: 3)},
          {'name': '2.3 إنشاء حساب - الخطوة 3: الصورة (نهاري ☀️)', 'id': 'register_step3_light', 'builder': () => const RegisterScreen(initialDarkMode: false, initialStep: 3)},
          {'name': 'إنشاء حساب جديد (الوضع الافتراضي)', 'id': 'register', 'builder': () => const RegisterScreen()},
          {'name': 'إنشاء حساب جديد (الوضع النهاري)', 'id': 'register_light', 'builder': () => const RegisterScreen(initialDarkMode: false)},
        ]
      },
      {
        'category': '2. الهيكل العام وشريط التنقل (Navigation & Shell)',
        'screens': [
          {'name': 'الإطار الرئيسي وشريط التنقل', 'id': 'main_shell', 'builder': () => const MainShellScreen()},
          {
            'name': 'القائمة المؤقتة لإنشاء المحتوى',
            'id': 'create_modal',
            'builder': () => Scaffold(
              backgroundColor: WadiqColors.obsidianBlack,
              body: Stack(
                children: [
                  const FeedScreen(),
                  Container(color: Colors.black54),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: CreateModalSheet(
                      onStoryTap: () {},
                      onReelTap: () {},
                      onPostTap: () {},
                    ),
                  ),
                ],
              ),
            ),
          },
        ]
      },
      {
        'category': '3. قسم الخلاصة والمنشورات (Feed)',
        'screens': [
          {'name': 'خلاصة المنشورات الرئيسية', 'id': 'feed', 'builder': () => const FeedScreen()},
          {'name': 'تفاصيل المنشور والتعليقات', 'id': 'post_detail', 'builder': () => PostDetailScreen(post: samplePost)},
          {'name': 'المحفوظات (الوضع الليلي 🌙)', 'id': 'saved_posts', 'builder': () => const SavedPostsScreen(initialDarkMode: true)},
          {'name': 'المحفوظات (الوضع النهاري ☀️)', 'id': 'saved_posts_light', 'builder': () => const SavedPostsScreen(initialDarkMode: false)},
        ]
      },
      {
        'category': '4. قسم الريلز والفيديوهات القصيرة (Reels)',
        'screens': [
          {'name': 'شاشة الريلز العامة (نمط تيك توك)', 'id': 'reels', 'builder': () => const ReelsScreen()},
          {'name': 'تفاصيل مقطع الريلز', 'id': 'reel_detail', 'builder': () => ReelDetailScreen(reel: sampleReel)},
        ]
      },
      {
        'category': '5. قسم النشر والكاميرا والتعديل (Creation)',
        'screens': [
          {'name': 'كاميرا تيك توك للتصوير (الوضع الليلي 🌙)', 'id': 'tiktok_camera', 'builder': () => const TikTokCameraScreen(isStoryMode: false, initialDarkMode: true)},
          {'name': 'كاميرا تيك توك للتصوير (الوضع النهاري ☀️)', 'id': 'tiktok_camera_light', 'builder': () => const TikTokCameraScreen(isStoryMode: false, initialDarkMode: false)},
          {'name': 'كاميرا القصة (الوضع الليلي 🌙)', 'id': 'tiktok_camera_story', 'builder': () => const TikTokCameraScreen(isStoryMode: true, initialDarkMode: true)},
          {'name': 'كاميرا القصة (الوضع النهاري ☀️)', 'id': 'tiktok_camera_story_light', 'builder': () => const TikTokCameraScreen(isStoryMode: true, initialDarkMode: false)},
          {
            'name': 'شاشة تعديل الوسائط (الوضع الليلي 🌙)',
            'id': 'media_edit',
            'builder': () => const MediaEditScreen(
              mediaPath: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              initialDarkMode: true,
            )
          },
          {
            'name': 'شاشة تعديل الوسائط (الوضع النهاري ☀️)',
            'id': 'media_edit_light',
            'builder': () => const MediaEditScreen(
              mediaPath: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              initialDarkMode: false,
            )
          },
          {
            'name': 'معاينة ونشر الريلز (الوضع الليلي 🌙)',
            'id': 'reel_publish',
            'builder': () => const ReelPublishPreviewScreen(
              mediaPath: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              soundTitle: 'الصوت الأصلي • ودق',
              audience: AudienceType.public,
              customAudienceUsers: {},
              exceptAudienceUsers: {},
              allowComments: true,
              whoCanComment: AudienceType.public,
              customCommenters: {},
              exceptCommenters: {},
              activeFilter: 'عادي',
              initialDarkMode: true,
            )
          },
          {
            'name': 'معاينة ونشر الريلز (الوضع النهاري ☀️)',
            'id': 'reel_publish_light',
            'builder': () => const ReelPublishPreviewScreen(
              mediaPath: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
              isVideo: true,
              soundTitle: 'الصوت الأصلي • ودق',
              audience: AudienceType.public,
              customAudienceUsers: {},
              exceptAudienceUsers: {},
              allowComments: true,
              whoCanComment: AudienceType.public,
              customCommenters: {},
              exceptCommenters: {},
              activeFilter: 'عادي',
              initialDarkMode: false,
            )
          },
          {
            'name': 'محرر منشورات فيسبوك - تصغير (الوضع الليلي 🌙)',
            'id': 'facebook_composer',
            'builder': () => const FacebookPostComposerScreen(initialDarkMode: true, initialZoomed: false),
          },
          {
            'name': 'محرر منشورات فيسبوك - تصغير (الوضع النهاري ☀️)',
            'id': 'facebook_composer_light',
            'builder': () => const FacebookPostComposerScreen(initialDarkMode: false, initialZoomed: false),
          },
          {
            'name': 'محرر منشورات فيسبوك - تكبير (الوضع الليلي 🌙)',
            'id': 'facebook_composer_max_dark',
            'builder': () => const FacebookPostComposerScreen(initialDarkMode: true, initialZoomed: true),
          },
          {
            'name': 'محرر منشورات فيسبوك - تكبير (الوضع النهاري ☀️)',
            'id': 'facebook_composer_max_light',
            'builder': () => const FacebookPostComposerScreen(initialDarkMode: false, initialZoomed: true),
          },
          {
            'name': 'إعدادات المنشور (الوضع الليلي 🌙)',
            'id': 'post_settings',
            'builder': () => const PostPublishSettingsScreen(
              content: 'منشور تجريبي لمنصة ودق',
              imagesBytes: [],
              location: 'جامعة بغداد',
              taggedFriends: ['ahmed', 'ali'],
              initialAudience: AudienceType.public,
              initialCustomAudience: {},
              initialExceptAudience: {},
              initialAllowComments: true,
              initialWhoCanComment: AudienceType.public,
              initialCustomCommenters: {},
              initialExceptCommenters: {},
              initialDarkMode: true,
            )
          },
          {
            'name': 'إعدادات المنشور (الوضع النهاري ☀️)',
            'id': 'post_settings_light',
            'builder': () => const PostPublishSettingsScreen(
              content: 'منشور تجريبي لمنصة ودق',
              imagesBytes: [],
              location: 'جامعة بغداد',
              taggedFriends: ['ahmed', 'ali'],
              initialAudience: AudienceType.public,
              initialCustomAudience: {},
              initialExceptAudience: {},
              initialAllowComments: true,
              initialWhoCanComment: AudienceType.public,
              initialCustomCommenters: {},
              initialExceptCommenters: {},
              initialDarkMode: false,
            )
          },
          {'name': 'إنشاء مجموعة أو كروب', 'id': 'create_group', 'builder': () => const CreateGroupOrChannelScreen(isChannel: false)},
          {'name': 'إنشاء قناة تعليمية', 'id': 'create_channel', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true)},
          {'name': 'إنشاء قناة 1: صورة واسم (ليلي)', 'id': 'create_channel_1', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 0, initialDarkMode: true)},
          {'name': 'إنشاء قناة 1: صورة واسم (نهاري)', 'id': 'create_channel_1_light', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 0, initialDarkMode: false)},
          {'name': 'إنشاء قناة 2: المعرف والنبذة (ليلي)', 'id': 'create_channel_2', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 1, initialDarkMode: true)},
          {'name': 'إنشاء قناة 2: المعرف والنبذة (نهاري)', 'id': 'create_channel_2_light', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 1, initialDarkMode: false)},
          {'name': 'إنشاء قناة 3: تأكيد (ليلي)', 'id': 'create_channel_3', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 2, initialDarkMode: true)},
          {'name': 'إنشاء قناة 3: تأكيد (نهاري)', 'id': 'create_channel_3_light', 'builder': () => const CreateGroupOrChannelScreen(isChannel: true, initialStep: 2, initialDarkMode: false)},
        ]
      },
      {
        'category': '6. قسم المراسلات والمحادثات (Chat)',
        'screens': [
          {'name': 'قائمة المحادثات والمجلدات (ليلي 🌙)', 'id': 'chat_list', 'builder': () => const ChatListScreen(initialDarkMode: true)},
          {'name': 'قائمة المحادثات والمجلدات (نهاري ☀️)', 'id': 'chat_list_light', 'builder': () => const ChatListScreen(initialDarkMode: false)},
          {'name': 'محادثة جديدة (ليلي 🌙)', 'id': 'new_chat', 'builder': () => const NewChatScreen(initialDarkMode: true)},
          {'name': 'محادثة جديدة (نهاري ☀️)', 'id': 'new_chat_light', 'builder': () => const NewChatScreen(initialDarkMode: false)},
          {'name': 'قائمة المراسلات مع الشريط السفلي (ليلي 🌙)', 'id': 'main_shell_chats_dark', 'builder': () => const MainShellScreen(initialTabIndex: 2, initialDarkMode: true)},
          {'name': 'قائمة المراسلات مع الشريط السفلي (نهاري ☀️)', 'id': 'main_shell_chats_light', 'builder': () => const MainShellScreen(initialTabIndex: 2, initialDarkMode: false)},
          {
            'name': 'غرفة الدردشة والبصمة الصوتية',
            'id': 'chat_room',
            'builder': () => const ChatRoomScreen(
              title: 'د. أحمد علي',
              subtitle: 'متصل الآن',
              avatarChar: 'أ',
              conversationId: 'chat_sample_1',
              recipientUsername: 'dr_ahmed',
            )
          },
          {
            'name': 'شاشة المكالمات الصوتية والمرئية',
            'id': 'call_screen',
            'builder': () => const CallScreen(
              targetName: 'د. أحمد علي',
              targetUsername: 'dr_ahmed',
              avatarChar: 'أ',
              isVideo: true,
            )
          },
          {
            'name': 'معلومات القناة والمشتركين (ليلي 🌙)',
            'id': 'channel_info',
            'builder': () => const ChannelInfoScreen(
              title: 'قناة الدفعة الثالثة',
              subtitle: '245 مشترك',
              isChannel: true,
              avatarChar: 'ق',
              targetId: 'channel_sample_1',
              initialDarkMode: true,
            )
          },
          {
            'name': 'معلومات القناة والمشتركين (نهاري ☀️)',
            'id': 'channel_info_light',
            'builder': () => const ChannelInfoScreen(
              title: 'قناة الدفعة الثالثة',
              subtitle: '245 مشترك',
              isChannel: true,
              avatarChar: 'ق',
              targetId: 'channel_sample_1',
              initialDarkMode: false,
            )
          },
          {
            'name': 'إعدادات القناة - تعديل، مشرفين وصلاحيات (ليلي 🌙)',
            'id': 'channel_management',
            'builder': () => const ChannelManagementScreen(
              conversationId: 'channel_sample_1',
              title: 'قناة الذكاء الاصطناعي العامة',
              description: 'قناة أكاديمية متخصصة في الذكاء الاصطناعي وخوارزميات التعلم الآلي',
              isChannel: true,
            ),
          },
          {
            'name': 'إعدادات المجموعة - صلاحيات والوضع البطيء (ليلي 🌙)',
            'id': 'group_management',
            'builder': () => const ChannelManagementScreen(
              conversationId: 'group_sample_1',
              title: 'مجموعة نقاشات الطلاب والواجبات',
              description: 'مجموعة دراسية للتعاون ومناقشة الحلول والتمارين الأكاديمية',
              isChannel: false,
            ),
          },
        ]
      },
      {
        'category': '7. قسم الدراسة والأكاديميا (Study & AI)',
        'screens': [
          {'name': 'الملف الشخصي والدراسة (ليلي 🌙)', 'id': 'study_hub', 'builder': () => const StudyScreen(initialDarkMode: true)},
          {'name': 'الملف الشخصي والدراسة (نهاري ☀️)', 'id': 'study_hub_light', 'builder': () => const StudyScreen(initialDarkMode: false)},
          {'name': 'المعلم الذكي ودق AI', 'id': 'ai_tutor', 'builder': () => const AiTutorScreen()},
          {'name': 'كيف تدرس؟ - تحديد أسلوب التعلم (ليلي 🌙)', 'id': 'how_to_study', 'builder': () => const HowToStudyScreen(initialDarkMode: true)},
          {'name': 'كيف تدرس؟ - تحديد أسلوب التعلم (نهاري ☀️)', 'id': 'how_to_study_light', 'builder': () => const HowToStudyScreen(initialDarkMode: false)},
          {
            'name': 'كيف تدرس؟ - الأسئلة التفاعلية (1/6)',
            'id': 'how_to_study_questions',
            'builder': () => const HowToStudyScreen(
              initialDarkMode: true,
              initialStep: 1,
              initialAnswers: {0: LearningStyle.visual},
            ),
          },
          {
            'name': 'كيف تدرس؟ - النتيجة والنصائح الذكية (ليلي 🌙)',
            'id': 'how_to_study_results',
            'builder': () => const HowToStudyScreen(
              initialDarkMode: true,
              initialStep: 7,
              initialAnswers: {
                0: LearningStyle.visual,
                1: LearningStyle.visual,
                2: LearningStyle.visual,
                3: LearningStyle.auditory,
                4: LearningStyle.kinesthetic,
                5: LearningStyle.visual,
              },
            ),
          },
          {
            'name': 'كيف تدرس؟ - النتيجة والنصائح الذكية (نهاري ☀️)',
            'id': 'how_to_study_results_light',
            'builder': () => const HowToStudyScreen(
              initialDarkMode: false,
              initialStep: 7,
              initialAnswers: {
                0: LearningStyle.visual,
                1: LearningStyle.visual,
                2: LearningStyle.visual,
                3: LearningStyle.auditory,
                4: LearningStyle.kinesthetic,
                5: LearningStyle.visual,
              },
            ),
          },

          {
            'name': 'تفاصيل المقرر الدراسي (ليلي 🌙)',
            'id': 'course_detail',
            'builder': () => const CourseDetailScreen(
              title: 'مسار تخصصي معتمد',
              instructor: 'أ.د. سمير البغدادي',
              progress: 0.60,
              lessonsCount: 18,
              icon: Icons.calculate_outlined,
              initialDarkMode: true,
            )
          },
          {
            'name': 'تفاصيل المقرر الدراسي (نهاري ☀️)',
            'id': 'course_detail_light',
            'builder': () => const CourseDetailScreen(
              title: 'مسار تخصصي معتمد',
              instructor: 'أ.د. سمير البغدادي',
              progress: 0.60,
              lessonsCount: 18,
              icon: Icons.calculate_outlined,
              initialDarkMode: false,
            )
          },
          {
            'name': 'مشغل الدرس والمحاضرة (ليلي 🌙)',
            'id': 'lesson_player',
            'builder': () => const LessonPlayerScreen(
              courseTitle: 'الذكاء الاصطناعي',
              lessonTitle: 'المحاضرة 1: مقدمة في خوارزميات التعلم الآلي',
              lessonDuration: '45:00',
              initialDarkMode: true,
            ),
          },
          {
            'name': 'مشغل الدرس والمحاضرة (نهاري ☀️)',
            'id': 'lesson_player_light',
            'builder': () => const LessonPlayerScreen(
              courseTitle: 'الذكاء الاصطناعي',
              lessonTitle: 'المحاضرة 1: مقدمة في خوارزميات التعلم الآلي',
              lessonDuration: '45:00',
              initialDarkMode: false,
            ),
          },
        ]
      },
      {
        'category': '8. الملف الشخصي، البحث، والإشعارات',
        'screens': [
          {
            'name': 'الملف الشخصي للمستخدم (ليلي 🌙)',
            'id': 'profile',
            'builder': () => const UserProfileScreen(
              name: 'طالب جامعي',
              role: 'طالب',
              avatarChar: 'ط',
              handle: '@student_wadiq',
              initialDarkMode: true,
            ),
          },
          {
            'name': 'الملف الشخصي للمستخدم (نهاري ☀️)',
            'id': 'profile_light',
            'builder': () => const UserProfileScreen(
              name: 'طالب جامعي',
              role: 'طالب',
              avatarChar: 'ط',
              handle: '@student_wadiq',
              initialDarkMode: false,
            ),
          },
          {'name': 'البحث الشامل في المنصة', 'id': 'global_search', 'builder': () => const GlobalSearchScreen()},
          {'name': 'مركز الإشعارات والتنبيهات (ليلي 🌙)', 'id': 'notifications', 'builder': () => const NotificationsScreen(initialDarkMode: true)},
          {'name': 'مركز الإشعارات والتنبيهات (نهاري ☀️)', 'id': 'notifications_light', 'builder': () => const NotificationsScreen(initialDarkMode: false)},
          {'name': 'قائمة المزيد', 'id': 'more_menu', 'builder': () => const MoreScreen()},
        ]
      },
      {
        'category': '9. قسم الإعدادات والتخصيص (Settings)',
        'screens': [
          {'name': 'الإعدادات العامة والخصوصية (ليلي 🌙)', 'id': 'settings_main', 'builder': () => const SettingsScreen(initialDarkMode: true)},
          {'name': 'الإعدادات العامة والخصوصية (نهاري ☀️)', 'id': 'settings_main_light', 'builder': () => const SettingsScreen(initialDarkMode: false)},
          {'name': 'مظهر الدردشة وحجم الخط', 'id': 'chat_appearance', 'builder': () => const ChatAppearanceSettingsScreen()},
          {'name': 'خلفيات المحادثات', 'id': 'chat_wallpaper', 'builder': () => const ChatWallpaperScreen()},
          {'name': 'سمات ألوان الشات', 'id': 'chat_color_theme', 'builder': () => const ChatColorThemeScreen()},
          {'name': 'إدارة مجلدات الدردشة', 'id': 'chat_folders', 'builder': () => const ChatFoldersSettingsScreen()},
          {'name': 'إنشاء مجلد دردشة جديد', 'id': 'create_chat_folder', 'builder': () => const CreateChatFolderScreen()},
          {'name': 'إعدادات الريلز الرئيسية', 'id': 'reels_main_settings', 'builder': () => const ReelsMainSettingsScreen()},
          {'name': 'حد وقت استخدام الريلز', 'id': 'reels_time_limit', 'builder': () => const ReelsTimeLimitScreen()},
          {'name': 'تفضيلات محتوى الريلز', 'id': 'reels_content_prefs', 'builder': () => const ReelsContentPreferencesScreen()},
          {'name': 'إعدادات التفاعل في الريلز', 'id': 'reels_interactions', 'builder': () => const ReelsInteractionsSettingsScreen()},
          {'name': 'مركز نشاط الريلز وتاريخ المشاهدات', 'id': 'reels_activity', 'builder': () => const ReelsActivityCenterScreen()},
          {'name': 'إدارة الريلز المتقدمة', 'id': 'reels_advanced_mgmt', 'builder': () => const ReelsAdvancedManagementScreen()},
        ]
      },
    ];
  }

  static Widget? getScreenById(String id) {
    if (id == 'catalog') {
      return const AllScreensCatalogScreen();
    }
    if (id == 'viewer') {
      return const AllScreensPresentationView(showOverlay: true);
    }
    if (id == 'viewer_clean') {
      return const AllScreensPresentationView(showOverlay: false);
    }
    for (final cat in getCategories()) {
      for (final s in (cat['screens'] as List<Map<String, dynamic>>)) {
        if (s['id'] == id) {
          final builder = s['builder'] as Widget Function();
          return builder();
        }
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final categories = getCategories();
    int totalScreens = 0;
    for (var cat in categories) {
      totalScreens += (cat['screens'] as List).length;
    }

    return Scaffold(
      backgroundColor: WadiqColors.obsidianBlack,
      appBar: AppBar(
        backgroundColor: WadiqColors.obsidianBlack,
        elevation: 0,
        title: Text("فهرس جميع صفحات التطبيق ($totalScreens صفحة)", style: WadiqTypography.titleLarge),
        actions: [
          IconButton(
            tooltip: "العرض التقديمي للشاشات",
            icon: const Icon(Icons.slideshow_rounded, color: WadiqColors.primaryAmber),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AllScreensPresentationView(showOverlay: true)),
              );
            },
          ),
        ],
        leading: IconButton(
          icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: categories.length,
        itemBuilder: (context, catIndex) {
          final cat = categories[catIndex];
          final screens = cat['screens'] as List<Map<String, dynamic>>;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  cat['category'] as String,
                  style: const TextStyle(
                    color: WadiqColors.primaryAmber,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              ...screens.map((s) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: WadiqColors.cardSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: WadiqColors.surfaceBorder, width: 0.8),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: WadiqColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.phone_android_rounded, color: Colors.cyanAccent, size: 22),
                    ),
                    title: Text(
                      s['name'] as String,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                    ),
                    subtitle: Text(
                      'ID: ${s['id']}',
                      style: const TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                    trailing: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text("فتح الشاشة", style: TextStyle(color: WadiqColors.primaryAmber, fontSize: 12, fontWeight: FontWeight.bold)),
                        SizedBox(width: 4),
                        Icon(Icons.arrow_forward_ios_rounded, color: WadiqColors.primaryAmber, size: 13),
                      ],
                    ),
                    onTap: () {
                      final widgetBuilder = s['builder'] as Widget Function();
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => widgetBuilder()),
                      );
                    },
                  ),
                );
              }),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}

class AllScreensPresentationView extends StatefulWidget {
  final int initialIndex;
  final bool showOverlay;
  const AllScreensPresentationView({
    super.key,
    this.initialIndex = 0,
    this.showOverlay = true,
  });

  @override
  State<AllScreensPresentationView> createState() => _AllScreensPresentationViewState();
}

class _AllScreensPresentationViewState extends State<AllScreensPresentationView> {
  late int currentIndex;
  late List<Map<String, dynamic>> flatScreens;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    flatScreens = [];
    for (final cat in AllScreensCatalogScreen.getCategories()) {
      for (final s in (cat['screens'] as List<Map<String, dynamic>>)) {
        flatScreens.add(s);
      }
    }
  }

  @override
  void disposeWidget() {
    _focusNode.dispose();
  }

  @override
  void dispose() {
    disposeWidget();
    super.dispose();
  }

  void _next() {
    if (currentIndex < flatScreens.length - 1) {
      setState(() => currentIndex++);
    }
  }

  void _prev() {
    if (currentIndex > 0) {
      setState(() => currentIndex--);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (flatScreens.isEmpty) return const SizedBox();
    final item = flatScreens[currentIndex];
    final builder = item['builder'] as Widget Function();

    return KeyboardListener(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: (event) {
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
              event.logicalKey == LogicalKeyboardKey.arrowDown ||
              event.logicalKey == LogicalKeyboardKey.keyN) {
            _next();
          } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft ||
              event.logicalKey == LogicalKeyboardKey.arrowUp ||
              event.logicalKey == LogicalKeyboardKey.keyP) {
            _prev();
          }
        }
      },
      child: Stack(
        children: [
          // Render current screen
          KeyedSubtree(
            key: ValueKey('screen_${item['id']}_$currentIndex'),
            child: builder(),
          ),

          // Hidden indicator for automation
          Positioned(
            left: 0,
            top: 0,
            width: 1,
            height: 1,
            child: Opacity(
              opacity: 0.01,
              child: Text('SCREEN_ACTIVE:${item['id']}', key: const ValueKey('active_indicator')),
            ),
          ),

          // Navigation bar (shown if showOverlay is true)
          if (widget.showOverlay)
            Positioned(
              top: 10,
              left: 12,
              right: 12,
              child: SafeArea(
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(25),
                      border: Border.all(color: WadiqColors.primaryAmber.withValues(alpha: 0.6), width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          tooltip: 'السابق',
                          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 16),
                          onPressed: currentIndex > 0 ? _prev : null,
                        ),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                "${currentIndex + 1}/${flatScreens.length}: ${item['name']}",
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: WadiqColors.primaryAmber,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                "ID: ${item['id']}",
                                style: const TextStyle(color: Colors.white60, fontSize: 10),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'التالي',
                          icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                          onPressed: currentIndex < flatScreens.length - 1 ? _next : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
