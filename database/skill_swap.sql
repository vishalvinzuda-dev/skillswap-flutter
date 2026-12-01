-- SkillSwap Local MySQL Database Schema & Seed Data
-- Database: `skill-swap` | Charset: utf8mb4 | Collation: utf8mb4_general_ci
-- Designed with clean relational structure & Firebase-compatible string UIDs

CREATE DATABASE IF NOT EXISTS `skill-swap`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_general_ci;

USE `skill-swap`;

SET FOREIGN_KEY_CHECKS = 0;

DROP TABLE IF EXISTS `recent_searches`;
DROP TABLE IF EXISTS `announcements`;
DROP TABLE IF EXISTS `platform_settings`;
DROP TABLE IF EXISTS `activity_logs`;
DROP TABLE IF EXISTS `session_messages`;
DROP TABLE IF EXISTS `sessions`;
DROP TABLE IF EXISTS `swap_requests`;
DROP TABLE IF EXISTS `user_skills`;
DROP TABLE IF EXISTS `skills`;
DROP TABLE IF EXISTS `categories`;
DROP TABLE IF EXISTS `users`;

SET FOREIGN_KEY_CHECKS = 1;

-- 1. USERS
CREATE TABLE `users` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `uid` VARCHAR(64) NOT NULL,
  `name` VARCHAR(120) NOT NULL,
  `email` VARCHAR(160) NOT NULL,
  `password_hash` VARCHAR(255) NOT NULL,
  `role` ENUM('Learner', 'Mentor', 'Senior Mentor', 'Admin') NOT NULL DEFAULT 'Learner',
  `title` VARCHAR(120) NOT NULL DEFAULT 'SkillSwap Member',
  `bio` TEXT NULL,
  `location` VARCHAR(120) NOT NULL DEFAULT '',
  `avatar_color` VARCHAR(16) NOT NULL DEFAULT '#38BDF8',
  `avatar_url` VARCHAR(255) NOT NULL DEFAULT '',
  `goal` ENUM('learn', 'teach', 'both') NOT NULL DEFAULT 'both',
  `experience_level` ENUM('Beginner', 'Intermediate', 'Expert') NOT NULL DEFAULT 'Intermediate',
  `status` ENUM('Active', 'Pending', 'Suspended') NOT NULL DEFAULT 'Active',
  `is_verified` TINYINT(1) NOT NULL DEFAULT 1,
  `is_online` TINYINT(1) NOT NULL DEFAULT 0,
  `rating` DECIMAL(3,2) NOT NULL DEFAULT 5.00,
  `swaps_count` INT UNSIGNED NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_users_uid` (`uid`),
  UNIQUE KEY `uq_users_email` (`email`),
  KEY `idx_users_role_status` (`role`, `status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 2. CATEGORIES
CREATE TABLE `categories` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `uid` VARCHAR(64) NOT NULL,
  `name` VARCHAR(100) NOT NULL,
  `slug` VARCHAR(100) NOT NULL,
  `description` TEXT NULL,
  `icon_key` VARCHAR(60) NOT NULL DEFAULT 'category',
  `color_hex` VARCHAR(16) NOT NULL DEFAULT '#7555F6',
  `is_active` TINYINT(1) NOT NULL DEFAULT 1,
  `sort_order` INT NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_categories_uid` (`uid`),
  UNIQUE KEY `uq_categories_slug` (`slug`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 3. SKILLS CATALOG (includes Admin moderation / approval workflow)
CREATE TABLE `skills` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `uid` VARCHAR(64) NOT NULL,
  `category_id` INT UNSIGNED NOT NULL,
  `title` VARCHAR(120) NOT NULL,
  `description` TEXT NULL,
  `level` ENUM('Beginner', 'Intermediate', 'Advanced', 'All Levels') NOT NULL DEFAULT 'Intermediate',
  `sessions_format` VARCHAR(80) NOT NULL DEFAULT '3 Sessions • 1 hr each',
  `icon_key` VARCHAR(60) NOT NULL DEFAULT 'star',
  `tag_label` VARCHAR(40) NOT NULL DEFAULT 'GENERAL',
  `tag_bg_hex` VARCHAR(16) NOT NULL DEFAULT '#EEF2FF',
  `tag_text_hex` VARCHAR(16) NOT NULL DEFAULT '#4F46E5',
  `requested_by_user_id` INT UNSIGNED NULL,
  `approval_status` ENUM('Pending', 'Approved', 'Rejected') NOT NULL DEFAULT 'Approved',
  `is_featured` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_skills_uid` (`uid`),
  KEY `idx_skills_category` (`category_id`),
  KEY `idx_skills_status` (`approval_status`),
  CONSTRAINT `fk_skills_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_skills_requester` FOREIGN KEY (`requested_by_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 4. USER SKILLS (User-wise Offered, Wanted to Learn, and Bookmarked skills)
CREATE TABLE `user_skills` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` INT UNSIGNED NOT NULL,
  `skill_id` INT UNSIGNED NULL,
  `skill_name` VARCHAR(120) NOT NULL,
  `relation_type` ENUM('offer', 'learn', 'bookmark') NOT NULL,
  `proficiency` ENUM('Beginner', 'Intermediate', 'Expert') NOT NULL DEFAULT 'Intermediate',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_user_skill_type` (`user_id`, `skill_name`, `relation_type`),
  KEY `idx_user_skills_user` (`user_id`, `relation_type`),
  CONSTRAINT `fk_user_skills_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_user_skills_skill` FOREIGN KEY (`skill_id`) REFERENCES `skills` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 5. SWAP REQUESTS (User-wise Incoming & Outgoing skill swaps)
CREATE TABLE `swap_requests` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `uid` VARCHAR(64) NOT NULL,
  `sender_id` INT UNSIGNED NOT NULL,
  `recipient_id` INT UNSIGNED NOT NULL,
  `offered_skill` VARCHAR(120) NOT NULL,
  `wanted_skill` VARCHAR(120) NOT NULL,
  `personal_note` TEXT NULL,
  `status` ENUM('Pending', 'Accepted', 'Declined', 'Completed', 'Cancelled') NOT NULL DEFAULT 'Pending',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_swap_uid` (`uid`),
  KEY `idx_swap_sender` (`sender_id`, `status`),
  KEY `idx_swap_recipient` (`recipient_id`, `status`),
  CONSTRAINT `fk_swap_sender` FOREIGN KEY (`sender_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_swap_recipient` FOREIGN KEY (`recipient_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 6. SESSIONS (User-wise Calendar & Scheduled Swap Sessions)
CREATE TABLE `sessions` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `uid` VARCHAR(64) NOT NULL,
  `swap_request_id` INT UNSIGNED NULL,
  `host_user_id` INT UNSIGNED NOT NULL,
  `guest_user_id` INT UNSIGNED NOT NULL,
  `title` VARCHAR(160) NOT NULL,
  `session_date` DATE NOT NULL,
  `start_time` VARCHAR(20) NOT NULL,
  `time_range` VARCHAR(40) NOT NULL,
  `duration_minutes` INT UNSIGNED NOT NULL DEFAULT 90,
  `platform` VARCHAR(60) NOT NULL DEFAULT 'Zoom',
  `status` ENUM('Confirmed', 'Pending', 'Completed', 'Cancelled') NOT NULL DEFAULT 'Confirmed',
  `highlight_color_hex` VARCHAR(16) NOT NULL DEFAULT '#7555F6',
  `notes` TEXT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_session_uid` (`uid`),
  KEY `idx_session_host` (`host_user_id`, `session_date`),
  KEY `idx_session_guest` (`guest_user_id`, `session_date`),
  CONSTRAINT `fk_session_swap` FOREIGN KEY (`swap_request_id`) REFERENCES `swap_requests` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_session_host` FOREIGN KEY (`host_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_session_guest` FOREIGN KEY (`guest_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 7. SESSION CHAT MESSAGES
CREATE TABLE `session_messages` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `session_id` INT UNSIGNED NOT NULL,
  `sender_user_id` INT UNSIGNED NOT NULL,
  `message` TEXT NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_session_msg` (`session_id`, `created_at`),
  CONSTRAINT `fk_msg_session` FOREIGN KEY (`session_id`) REFERENCES `sessions` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_msg_sender` FOREIGN KEY (`sender_user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 8. ADMIN ACTIVITY LOGS
CREATE TABLE `activity_logs` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `actor_user_id` INT UNSIGNED NULL,
  `activity_type` ENUM('user', 'skill', 'swap', 'system') NOT NULL,
  `title` VARCHAR(160) NOT NULL,
  `subtitle` VARCHAR(255) NOT NULL,
  `details` TEXT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_activity_type` (`activity_type`, `created_at`),
  CONSTRAINT `fk_activity_actor` FOREIGN KEY (`actor_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 9. PLATFORM SETTINGS
CREATE TABLE `platform_settings` (
  `setting_key` VARCHAR(80) NOT NULL,
  `setting_value` TEXT NOT NULL,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`setting_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 10. ADMIN ANNOUNCEMENTS
CREATE TABLE `announcements` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `admin_user_id` INT UNSIGNED NULL,
  `title` VARCHAR(160) NOT NULL,
  `message` TEXT NOT NULL,
  `target_count` INT UNSIGNED NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  CONSTRAINT `fk_announce_admin` FOREIGN KEY (`admin_user_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- 11. USER RECENT SEARCHES
CREATE TABLE `recent_searches` (
  `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
  `user_id` INT UNSIGNED NOT NULL,
  `query_text` VARCHAR(120) NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_user_search` (`user_id`, `query_text`),
  CONSTRAINT `fk_search_user` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

-- =====================================================================
-- SEED DATA
-- Demo Passwords:
--   Standard Users: 123456
--   Admin User (john@skillswap.com): admin123
-- =====================================================================

INSERT INTO `users` (`id`, `uid`, `name`, `email`, `password_hash`, `role`, `title`, `bio`, `location`, `avatar_color`, `goal`, `experience_level`, `status`, `is_verified`, `is_online`, `rating`, `swaps_count`) VALUES
(1,  'usr_admin',   'John Admin',      'john@skillswap.com',    '$2y$12$tRWdliIOOhuomCI6Haix3.OVNITSW25WyFGx7EMOGT9dC4W9iTmWW', 'Admin',         'Platform Administrator',   'Overseeing SkillSwap community safety, categories, and skill approvals.', 'San Francisco, CA', '#7555F6', 'both', 'Expert', 'Active', 1, 1, 5.00, 0),
(2,  'usr_sarah',   'Sarah Jenkins',   'sarah.j@uxdesign.com',  '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Senior Mentor', 'Senior UI Designer',       'UI/UX Designer with a passion for clean interfaces and user-centric designs.', 'San Francisco, CA', '#38BDF8', 'both', 'Expert', 'Active', 1, 1, 4.95, 24),
(3,  'usr_alex_j',  'Alex Johnson',    'alex.j@example.com',    '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Learner',       'Product Enthusiast',       'Learning UI/UX design and mobile development while sharing photography.', 'Austin, TX',        '#7555F6', 'both', 'Intermediate', 'Active', 1, 1, 4.80, 6),
(4,  'usr_marcus_a','Marcus Aurelius', 'm.aurelius@stoic.io',   '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Learner',       'Philosophy & Ethics',      'Sharing practical stoic philosophy, meditation, and structured journaling.', 'Rome, Italy',      '#F59E0B', 'both', 'Expert', 'Pending', 1, 1, 4.90, 9),
(5,  'usr_alex_r',  'Alex Rivera',     'alex.r@product.io',     '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Mentor',        'Senior Product Designer',  'Helping builders craft fluid micro-interactions and mobile architectures.', 'New York, NY',     '#10B981', 'both', 'Expert', 'Active', 1, 0, 4.88, 15),
(6,  'usr_jessica', 'Jessica Wong',    'jessica.w@studio.co',   '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Senior Mentor', 'Creative Director',        'Brand systems, visual storytelling, and design leadership mentor.', 'Los Angeles, CA',  '#EC4899', 'teach', 'Expert', 'Active', 1, 1, 4.96, 31),
(7,  'usr_marcus_s','Marcus Sterling', 'm.sterling@design.uk',  '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Senior Mentor', 'Expert UI/UX Designer',    'Portfolio reviews, visual arts, and scalable design systems in Figma.', 'London, UK',       '#7C3AED', 'both', 'Expert', 'Active', 1, 1, 4.92, 18),
(8,  'usr_david_k', 'David Kim',       'david.k@mobiledev.io',  '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Mentor',        'Staff Mobile Engineer',    'Flutter, React Native, and high-performance Python backend APIs.', 'Seattle, WA',      '#3B82F6', 'both', 'Expert', 'Active', 1, 1, 4.91, 21),
(9,  'usr_david_c', 'David Chen',      'd.chen@coder.net',      '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Mentor',        'Backend Architect',        'Distributed systems, ethical negotiation, and technical leadership.', 'Chicago, IL',      '#6366F1', 'teach', 'Expert', 'Suspended', 1, 0, 4.50, 7),
(10, 'usr_sophia_p','Sophia Patel',    'sophia.p@growth.io',    '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Mentor',        'VP of Growth & SEO',       'Content strategy, organic acquisition, and SaaS positioning.', 'Boston, MA',       '#10B981', 'both', 'Expert', 'Active', 1, 1, 4.89, 14),
(11, 'usr_elena',   'Elena Gilbert',   'elena.g@uxlab.io',      '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Senior Mentor', 'Senior UI/UX Designer',    'Advanced app layouts, accessibility, and interactive prototyping.', 'Toronto, Canada',  '#7555F6', 'both', 'Expert', 'Active', 1, 1, 4.97, 27),
(12, 'usr_sophia_w','Dr. Sophia Wang', 'sophia.w@ailabs.edu',   '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Senior Mentor', 'AI & Data Scientist',      'Python basics, machine learning fundamentals, and applied NLP.', 'Palo Alto, CA',    '#F59E0B', 'teach', 'Expert', 'Active', 1, 1, 4.98, 19),
(13, 'usr_emily',   'Emily Watson',    'e.watson@creative.com', '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Learner',       'Digital Illustrator',      'Exploring modern pottery, barista craft, and digital illustration.', 'Portland, OR',     '#EC4899', 'both', 'Intermediate', 'Active', 1, 0, 4.85, 5),
(14, 'usr_carlos',  'Carlos Rivera',   'carlos.r@datasci.org',  '$2y$12$Wrin.rKnPP52c241Ijwp/u/PTSyunOB3VQTTGtx1nalpdH9tiD7fq', 'Mentor',        'Cloud & GraphQL Engineer', 'Full-stack GraphQL APIs, TypeScript, and cloud architectures.', 'Miami, FL',        '#06B6D4', 'both', 'Expert', 'Active', 1, 1, 4.87, 11);

INSERT INTO `categories` (`id`, `uid`, `name`, `slug`, `description`, `icon_key`, `color_hex`, `is_active`, `sort_order`) VALUES
(1, 'cat_design',      'Design',               'design',      'UI/UX, Graphic Design, Figma, 3D Modeling & Illustration', 'palette',    '#7555F6', 1, 1),
(2, 'cat_coding',      'Development',          'development', 'Flutter, Python, React Native, GraphQL & Cloud Engineering', 'code',       '#3B82F6', 1, 2),
(3, 'cat_marketing',   'Marketing',            'marketing',   'Content Strategy, SEO, Growth & Brand Positioning',          'campaign',   '#F59E0B', 1, 3),
(4, 'cat_business',    'Business',             'business',    'Negotiation, Product Management, Strategy & Leadership',     'trending_up','#10B981', 1, 4),
(5, 'cat_music',       'Music',                'music',       'Guitar, Piano, Music Theory & Sound Production',             'music_note', '#EC4899', 1, 5),
(6, 'cat_cooking',     'Cooking',              'cooking',     'Culinary Fundamentals, Barista Craft & Baking',              'restaurant', '#EF4444', 1, 6),
(7, 'cat_languages',   'Languages',            'languages',   'French, Spanish, Russian & Conversational Fluency',          'translate',  '#06B6D4', 1, 7),
(8, 'cat_fitness',     'Fitness',              'fitness',     'Yoga, Mindfulness, Posture & Strength Training',             'fitness',    '#8B5CF6', 1, 8);

INSERT INTO `skills` (`id`, `uid`, `category_id`, `title`, `description`, `level`, `sessions_format`, `icon_key`, `tag_label`, `tag_bg_hex`, `tag_text_hex`, `requested_by_user_id`, `approval_status`, `is_featured`) VALUES
(1,  'sk_ui_design',   1, 'UI Design',                   'User interfaces, visual hierarchy, and clean modern layout systems.',       'Intermediate', '4 Sessions • 1 hr each',   'dashboard',    'DESIGN',    '#F3E8FF', '#7555F6', 2,  'Approved', 1),
(2,  'sk_ux_research', 1, 'UX Research',                 'User personas, interviews, usability testing, and synthesis methods.',     'Intermediate', '3 Sessions • 1 hr each',   'search',       'DESIGN',    '#F3E8FF', '#7555F6', 2,  'Approved', 0),
(3,  'sk_motion',      1, 'Motion Graphics',             'After Effects, Lottie animations, and micro-interaction choreography.',    'Intermediate', '3 Sessions • 45 mins each','movie',        'DESIGN',    '#F3E8FF', '#7555F6', 5,  'Approved', 0),
(4,  'sk_illust',      1, 'Illustration',                'Digital character design, color harmony, and vector brushwork.',           'Beginner',     '4 Sessions • 1 hr each',   'palette',      'DESIGN',    '#F3E8FF', '#7555F6', 13, 'Approved', 0),
(5,  'sk_logo',        1, 'Logo Design',                 'Brand identity, grids, typography pairing, and scalable vector marks.',    'Intermediate', '2 Sessions • 1 hr each',   'crop',         'DESIGN',    '#F3E8FF', '#7555F6', 6,  'Approved', 0),
(6,  'sk_figma_tokens',1, 'Design Systems with Figma Tokens', 'Scalable component libraries, variables, and design-to-dev handoff.', 'Intermediate', '3 Sessions • 1 hr each',   'layers',       'DESIGN',    '#F3E8FF', '#7555F6', 7,  'Approved', 1),
(7,  'sk_flutter',     2, 'Flutter & Dart',              'Cross-platform app architecture, state management, and custom animations.', 'Intermediate', '5 Sessions • 1 hr each',   'code',         'AI & TECH', '#E0F2FE', '#0284C7', 8,  'Approved', 1),
(8,  'sk_python_ml',   2, 'Python & Machine Learning',   'Clean Python APIs, pandas data workflows, and introductory ML models.',    'Beginner',     '4 Sessions • 1.5 hrs each','terminal',     'AI & TECH', '#E0F2FE', '#0284C7', 12, 'Approved', 1),
(9,  'sk_graphql',     2, 'Full-Stack GraphQL APIs',     'Schema design, resolvers, caching, and production GraphQL security.',      'Advanced',     '5 Sessions • 1 hr each',   'hub',          'AI & TECH', '#E0F2FE', '#0284C7', 14, 'Approved', 0),
(10, 'sk_seo',         3, 'Content Strategy & SEO',      'Search intent mapping, editorial calendars, and organic growth loops.',    'Intermediate', '3 Sessions • 1 hr each',   'campaign',     'MARKETING', '#FEF3C7', '#D97706', 10, 'Approved', 0),
(11, 'sk_french',      7, 'French Conversation',         'Everyday spoken fluency, pronunciation, and real-world dialogue.',          'Beginner',     '4 Sessions • 1 hr each',   'translate',    'LANGUAGES', '#ECFEFF', '#0891B2', 7,  'Approved', 0),
(12, 'sk_guitar',      5, 'Guitar Practice & Theory',    'Chord voicings, fingerstyle technique, and improvisation fundamentals.',   'Beginner',     '4 Sessions • 1 hr each',   'music_note',   'MUSIC',     '#FCE7F3', '#DB2777', 3,  'Approved', 0),
(13, 'sk_barista',     6, 'Barista Fundamentals',        'Espresso extraction, milk texturing, and pour-over brewing science.',      'Beginner',     '2 Sessions • 45 mins each','coffee',       'COOKING',   '#FEE2E2', '#DC2626', 13, 'Approved', 0),
(14, 'sk_prompt_eng',  2, 'Advanced Prompt Engineering', 'Structured reasoning, tool-use prompting, and evaluation harnesses.',      'Advanced',     '4 Sessions • 1 hr each',   'psychology',   'AI & TECH', '#E0F2FE', '#0284C7', 3,  'Pending',  0),
(15, 'sk_motion_ux',   1, 'Motion Principles in UX',     'Choreography curves, spatial continuity, and tactile UI feedback.',        'Intermediate', '3 Sessions • 45 mins each','animation',    'DESIGN',    '#F3E8FF', '#7555F6', 2,  'Pending',  0),
(16, 'sk_negotiation', 4, 'Ethical Negotiation',         'Principled bargaining, active listening, and win-win deal structuring.',   'All Levels',   '2 Sessions • 1.5 hrs each','handshake',    'BUSINESS',  '#DCFCE7', '#15803D', 9,  'Pending',  0),
(17, 'sk_crypto_arb',  4, 'High-Frequency Crypto Arbitrage', 'Unverified speculative trading claim flagged during moderation.',       'All Levels',   '1 Session • 30 mins',      'warning',      'BUSINESS',  '#FEE2E2', '#DC2626', 4,  'Rejected', 0);

INSERT INTO `user_skills` (`user_id`, `skill_id`, `skill_name`, `relation_type`, `proficiency`) VALUES
-- Sarah Jenkins (user 2)
(2, 1,  'UI Design',        'offer',    'Expert'),
(2, 6,  'Prototyping',      'offer',    'Expert'),
(2, 6,  'Figma',            'offer',    'Expert'),
(2, 5,  'Photography',      'offer',    'Intermediate'),
(2, 11, 'French',           'learn',    'Beginner'),
(2, 12, 'Guitar',           'learn',    'Beginner'),
(2, 10, 'Public Speaking',  'learn',    'Intermediate'),
(2, 2,  'UX Research',      'bookmark', 'Intermediate'),
-- Alex Johnson (user 3)
(3, 5,  'Photography',      'offer',    'Intermediate'),
(3, 12, 'Guitar',           'offer',    'Intermediate'),
(3, 1,  'UI Design',        'learn',    'Beginner'),
(3, 7,  'Flutter & Dart',   'learn',    'Beginner'),
(3, 8,  'Python',           'learn',    'Beginner'),
(3, 2,  'UX Research',      'bookmark', 'Beginner'),
-- Marcus Aurelius (user 4)
(4, NULL, 'Stoic Philosophy', 'offer',  'Expert'),
(4, NULL, 'Meditation',       'offer',  'Expert'),
(4, 1,  'UI/UX Design',       'learn',  'Beginner'),
-- Alex Rivera (user 5)
(5, 3,  'Motion Graphics',  'offer',    'Expert'),
(5, 7,  'Flutter',          'offer',    'Expert'),
(5, 1,  'UI/UX Design',     'offer',    'Expert'),
(5, 10, 'Creative Writing', 'learn',    'Beginner'),
-- Jessica Wong (user 6)
(6, 5,  'Branding',         'offer',    'Expert'),
(6, 1,  'Strategy',         'offer',    'Expert'),
-- Marcus Sterling (user 7)
(7, 1,  'Visual Arts',      'offer',    'Expert'),
(7, 5,  'Branding',         'offer',    'Expert'),
(7, 6,  'UI Layout',        'offer',    'Expert'),
(7, 7,  'React Native',     'learn',    'Beginner'),
-- David Kim (user 8)
(8, 7,  'Flutter',          'offer',    'Expert'),
(8, 7,  'React Native',     'offer',    'Expert'),
(8, 8,  'Python APIs',      'offer',    'Expert'),
(8, 1,  'UI Design',        'learn',    'Intermediate'),
-- Sophia Patel (user 10)
(10, 10,'Content Strategy', 'offer',    'Expert'),
(10, 10,'SEO',              'offer',    'Expert'),
-- Elena Gilbert (user 11)
(11, 1, 'UI Design',        'offer',    'Expert'),
(11, 2, 'UX Research',      'offer',    'Expert'),
-- Dr. Sophia Wang (user 12)
(12, 8, 'Python & Machine Learning', 'offer', 'Expert');

INSERT INTO `swap_requests` (`id`, `uid`, `sender_id`, `recipient_id`, `offered_skill`, `wanted_skill`, `personal_note`, `status`) VALUES
-- Incoming for Sarah Jenkins (user 2) & Outgoing from Sarah Jenkins
(1, 'swp_1', 4,  2, 'Stoic Philosophy', 'UI/UX Design',    'Greetings Sarah! I would love to trade practical stoic philosophy sessions for UI/UX feedback on my journal app.', 'Pending'),
(2, 'swp_2', 8,  2, 'React Native',     'User Research',   'Hey Sarah, happy to help you build cross-platform mobile apps in exchange for user interview frameworks.', 'Accepted'),
(3, 'swp_3', 13, 2, 'Calligraphy',      'Typography',      'Loved your typography grid workshop! Happy to swap brush calligraphy fundamentals.', 'Completed'),
(4, 'swp_4', 2,  5, 'UI/UX Design',     'Motion Graphics', 'Hi Alex! Would love to learn micro-interaction timing in exchange for design system tokens.', 'Accepted'),
(5, 'swp_5', 2,  11,'Prototyping',      'UX Research',     'Looking forward to swapping advanced Figma prototyping for usability synthesis.', 'Completed'),
-- Incoming & Outgoing for Alex Johnson (user 3)
(6, 'swp_6', 7,  3, 'UI Layout',        'Photography',     'Alex, I saw your street photography portfolio! Would love to swap UI layout critique.', 'Pending'),
(7, 'swp_7', 3,  8, 'Guitar',           'Flutter & Dart',  'Hi David! Happy to teach fingerstyle guitar basics if you can guide me through Flutter widgets.', 'Accepted');

INSERT INTO `sessions` (`id`, `uid`, `swap_request_id`, `host_user_id`, `guest_user_id`, `title`, `session_date`, `start_time`, `time_range`, `duration_minutes`, `platform`, `status`, `highlight_color_hex`, `notes`) VALUES
(1, 'ses_1', 4,    2, 5,  'Branding Workshop',                    '2026-12-05', '10:00 AM', '10:00 AM - 11:30 AM', 90, 'Zoom',        'Confirmed', '#7555F6', 'Bring brand moodboards and Figma typography scale.'),
(2, 'ses_2', 2,    2, 8,  'Advanced Python & API Workshop',       '2026-12-08', '02:00 PM', '02:00 PM - 03:30 PM', 90, 'Google Meet', 'Confirmed', '#3B82F6', 'REST API auth patterns and mobile client integration.'),
(3, 'ses_3', NULL, 2, 11, 'UI Design Workshop',                   '2026-12-12', '10:00 AM', '10:00 - 11:30 AM',    90, 'Zoom',        'Confirmed', '#7555F6', 'Interactive component variants and layout grids.'),
(4, 'ses_4', NULL, 2, 7,  'UI Design Mentorship & Portfolio Review','2026-12-19','02:00 PM', '14:00 - 15:30',       90, 'Google Meet', 'Confirmed', '#7C3AED', 'Case study storytelling and visual polish.'),
(5, 'ses_5', NULL, 2, 12, 'Python Basics & Machine Learning',     '2026-12-24', '04:00 PM', '16:00 - 17:30',       90, 'Zoom',        'Confirmed', '#F59E0B', 'Intro to scikit-learn pipelines.'),
(6, 'ses_6', 7,    3, 8,  'Mobile App Architecture',              '2026-12-15', '11:00 AM', '11:00 - 12:30 PM',    90, 'Zoom',        'Confirmed', '#10B981', 'Flutter state management and REST repository layer.'),
(7, 'ses_7', NULL, 3, 6,  'Design Systems in Figma',              '2027-01-05', '01:00 PM', '13:00 - 14:00',       60, 'Zoom',        'Confirmed', '#38BDF8', 'Color tokens and reusable button primitives.');

INSERT INTO `session_messages` (`session_id`, `sender_user_id`, `message`) VALUES
(1, 5, 'Hey Sarah! Ready when you are with the Figma links.'),
(1, 2, 'Just pulled up the design system components!'),
(4, 7, 'Hey! Ready when you are with the Figma portfolio links.'),
(4, 2, 'Uploading the latest case study slides now!');

INSERT INTO `activity_logs` (`actor_user_id`, `activity_type`, `title`, `subtitle`, `details`) VALUES
(3,  'user',   'New user registered',            'Alex Johnson joined the platform',           'Registered with email alex.j@example.com from Austin, TX'),
(2,  'skill',  'Skill "React Native" approved',  'Verified for mentor Sarah Jenkins',          'Approved under Development & Mobile category'),
(5,  'swap',   'Swap accepted',                  'UI/UX Design for Motion Graphics',           'Swap between Sarah Jenkins and Alex Rivera accepted'),
(8,  'skill',  'Skill "Flutter & Dart" approved','Verified for mentor David Kim',              'Approved with 5-session curriculum'),
(4,  'user',   'New mentor verification',        'Marcus Aurelius requested review',           'Pending profile verification under Philosophy & Ethics'),
(1,  'system', 'Database initialized',           'Local MySQL skill-swap schema deployed',     'Configured utf8mb4_general_ci tables for users, skills, swaps, and sessions');

INSERT INTO `platform_settings` (`setting_key`, `setting_value`) VALUES
('maintenance_mode', 'false'),
('push_notifications', 'true'),
('email_alerts', 'false'),
('admin_email', 'john@skillswap.com');

INSERT INTO `announcements` (`admin_user_id`, `title`, `message`, `target_count`) VALUES
(1, 'Welcome to SkillSwap 2.0', 'All skills, swaps, and sessions are now synced in real time.', 14);

INSERT INTO `recent_searches` (`user_id`, `query_text`) VALUES
(2, 'Figma Pro'),
(2, 'React.js'),
(2, 'Product Management'),
(2, 'Photography'),
(3, 'Flutter'),
(3, 'UI Design');
