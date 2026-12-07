-- 图书馆占座治理平台 · 业务表 + 演示数据
-- 依赖 RuoYi 基础表（sys_user/sys_role/sys_menu 等）已存在
SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- 1. 业务表
CREATE TABLE IF NOT EXISTS area (
  id BIGINT NOT NULL AUTO_INCREMENT,
  name VARCHAR(64) NOT NULL,
  floor VARCHAR(16) DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='区域';

CREATE TABLE IF NOT EXISTS camera (
  id BIGINT NOT NULL AUTO_INCREMENT,
  area_id BIGINT NOT NULL,
  name VARCHAR(64) NOT NULL,
  source_type VARCHAR(16) NOT NULL DEFAULT 'images',
  source_uri VARCHAR(255) DEFAULT NULL,
  baseline_path VARCHAR(255) DEFAULT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'unknown',
  last_online_at DATETIME DEFAULT NULL,
  PRIMARY KEY (id),
  KEY idx_camera_area (area_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='摄像头';

CREATE TABLE IF NOT EXISTS seat (
  id BIGINT NOT NULL AUTO_INCREMENT,
  area_id BIGINT NOT NULL,
  camera_id BIGINT NOT NULL,
  code VARCHAR(32) NOT NULL,
  roi_json JSON NOT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'free',
  current_reader_id BIGINT DEFAULT NULL,
  current_occupancy_id BIGINT DEFAULT NULL,
  version INT NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_seat_area_code (area_id, code),
  KEY idx_seat_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='座位';

CREATE TABLE IF NOT EXISTS reader (
  id BIGINT NOT NULL AUTO_INCREMENT,
  student_no VARCHAR(32) NOT NULL,
  name VARCHAR(64) NOT NULL,
  email VARCHAR(128) DEFAULT NULL,
  phone VARCHAR(32) DEFAULT NULL,
  department VARCHAR(64) DEFAULT NULL,
  in_campus TINYINT(1) NOT NULL DEFAULT 0,
  last_access_at DATETIME DEFAULT NULL,
  last_direction VARCHAR(8) DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_reader_student_no (student_no)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='读者';

CREATE TABLE IF NOT EXISTS access_event (
  id BIGINT NOT NULL AUTO_INCREMENT,
  reader_id BIGINT NOT NULL,
  gate_id VARCHAR(32) DEFAULT NULL,
  direction VARCHAR(8) NOT NULL,
  occurred_at DATETIME NOT NULL,
  external_id VARCHAR(64) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_access_external (external_id),
  KEY idx_access_reader_time (reader_id, occurred_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='闸机事件';

CREATE TABLE IF NOT EXISTS occupancy (
  id BIGINT NOT NULL AUTO_INCREMENT,
  seat_id BIGINT NOT NULL,
  reader_id BIGINT NOT NULL,
  started_at DATETIME NOT NULL,
  ended_at DATETIME DEFAULT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'active',
  source VARCHAR(16) DEFAULT NULL,
  last_gate_out_at DATETIME DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_occ_seat (seat_id),
  KEY idx_occ_reader (reader_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='占用历史';

CREATE TABLE IF NOT EXISTS detection (
  id BIGINT NOT NULL AUTO_INCREMENT,
  seat_id BIGINT NOT NULL,
  camera_id BIGINT NOT NULL,
  captured_at DATETIME NOT NULL,
  state VARCHAR(16) NOT NULL,
  diff_ratio DOUBLE DEFAULT NULL,
  confidence DOUBLE DEFAULT NULL,
  evidence_path VARCHAR(255) DEFAULT NULL,
  evidence_hash VARCHAR(64) DEFAULT NULL,
  worker_version VARCHAR(32) DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_det_seat_time (seat_id, captured_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='桌面检测';

CREATE TABLE IF NOT EXISTS ticket (
  id BIGINT NOT NULL AUTO_INCREMENT,
  type VARCHAR(16) NOT NULL,
  seat_id BIGINT NOT NULL,
  occupancy_id BIGINT DEFAULT NULL,
  reader_id BIGINT DEFAULT NULL,
  status VARCHAR(24) NOT NULL DEFAULT 'candidate',
  priority INT NOT NULL DEFAULT 100,
  reason VARCHAR(255) DEFAULT NULL,
  detected_at DATETIME NOT NULL,
  queued_at DATETIME DEFAULT NULL,
  collected_at DATETIME DEFAULT NULL,
  claimed_at DATETIME DEFAULT NULL,
  locker_id BIGINT DEFAULT NULL,
  operator_id BIGINT DEFAULT NULL,
  evidence_detection_id BIGINT DEFAULT NULL,
  notes TEXT DEFAULT NULL,
  version INT NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_ticket_status_priority (status, priority),
  KEY idx_ticket_seat (seat_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='清收工单';

CREATE TABLE IF NOT EXISTS locker (
  id BIGINT NOT NULL AUTO_INCREMENT,
  area_id BIGINT NOT NULL,
  code VARCHAR(32) NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'free',
  current_ticket_id BIGINT DEFAULT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uk_locker_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='置物柜';

CREATE TABLE IF NOT EXISTS notification (
  id BIGINT NOT NULL AUTO_INCREMENT,
  ticket_id BIGINT NOT NULL,
  reader_id BIGINT DEFAULT NULL,
  channel VARCHAR(16) NOT NULL,
  recipient VARCHAR(128) DEFAULT NULL,
  content TEXT NOT NULL,
  status VARCHAR(16) NOT NULL DEFAULT 'pending',
  sent_at DATETIME DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_notify_ticket (ticket_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='通知';

CREATE TABLE IF NOT EXISTS audit_log (
  id BIGINT NOT NULL AUTO_INCREMENT,
  actor_type VARCHAR(16) NOT NULL,
  actor_id BIGINT DEFAULT NULL,
  action VARCHAR(64) NOT NULL,
  object_type VARCHAR(32) NOT NULL,
  object_id BIGINT NOT NULL,
  before_json JSON DEFAULT NULL,
  after_json JSON DEFAULT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_audit_object (object_type, object_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='审计日志';

CREATE TABLE IF NOT EXISTS rule_config (
  id BIGINT NOT NULL AUTO_INCREMENT,
  config_key VARCHAR(64) NOT NULL,
  config_value VARCHAR(128) NOT NULL,
  value_type VARCHAR(16) NOT NULL DEFAULT 'str',
  description VARCHAR(255) DEFAULT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uk_rule_key (config_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='规则参数';

-- 2. 清理演示数据（保留 RuoYi 系统表）
DELETE FROM notification;
DELETE FROM audit_log;
DELETE FROM ticket;
DELETE FROM detection;
DELETE FROM occupancy;
DELETE FROM access_event;
DELETE FROM seat;
DELETE FROM reader;
DELETE FROM locker;
DELETE FROM camera;
DELETE FROM area;
DELETE FROM rule_config;

-- 3. 区域/摄像头/规则
INSERT INTO area (id,name,floor) VALUES (1,'A区','二层');
INSERT INTO camera (id,area_id,name,source_type,source_uri,baseline_path,status,last_online_at) VALUES (1,1,'A区演示摄像头','images','asset/Desk/with_person/base.png','asset/Desk/with_person/base.png','online',NOW());
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('scan_interval_minutes','10','int','扫描周期');
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('grace_hours','4','int','疑似占座宽限期');
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('no_owner_buffer_hours','24','int','无主占用缓冲期');
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('storage_days','30','int','物品保管期');
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('evidence_days','7','int','证据保留天数');
INSERT INTO rule_config (config_key,config_value,value_type,description) VALUES ('stable_frames','2','int','连续稳定帧数');

-- 4. 读者 / 闸机
INSERT INTO reader (id,student_no,name,email,phone,department,in_campus,last_access_at,last_direction) VALUES (1,'S001','张三','zhangsan@example.com','13800000001','计算机学院',1,NOW(),'in');
INSERT INTO reader (id,student_no,name,email,phone,department,in_campus,last_access_at,last_direction) VALUES (2,'S002','李四','lisi@example.com','13800000002','软件学院',0,NOW(),'out');
INSERT INTO reader (id,student_no,name,email,phone,department,in_campus,last_access_at,last_direction) VALUES (3,'S003','王五','wangwu@example.com','13800000003','信息学院',0,NOW(),'out');
INSERT INTO reader (id,student_no,name,email,phone,department,in_campus,last_access_at,last_direction) VALUES (4,'S004','赵六','zhaoliu@example.com','13800000004','计算机学院',0,NOW(),'out');
INSERT INTO reader (id,student_no,name,email,phone,department,in_campus,last_access_at,last_direction) VALUES (5,'S005','孙七','sunqi@example.com','13800000005','软件学院',0,NOW(),'out');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (1,1,'GATE-01','in',DATE_SUB(NOW(), INTERVAL 2 HOUR),'E-001');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (2,2,'GATE-01','in',DATE_SUB(NOW(), INTERVAL 6 HOUR),'E-002');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (3,2,'GATE-01','out',DATE_SUB(NOW(), INTERVAL 5 HOUR),'E-003');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (4,3,'GATE-01','in',DATE_SUB(NOW(), INTERVAL 7 HOUR),'E-004');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (5,3,'GATE-01','out',DATE_SUB(NOW(), INTERVAL 6 HOUR),'E-005');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (6,4,'GATE-01','in',DATE_SUB(NOW(), INTERVAL 9 HOUR),'E-006');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (7,4,'GATE-01','out',DATE_SUB(NOW(), INTERVAL 8 HOUR),'E-007');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (8,5,'GATE-01','in',DATE_SUB(NOW(), INTERVAL 10 HOUR),'E-008');
INSERT INTO access_event (id,reader_id,gate_id,direction,occurred_at,external_id) VALUES (9,5,'GATE-01','out',DATE_SUB(NOW(), INTERVAL 9 HOUR),'E-009');

-- 5. 占用
INSERT INTO occupancy (id,seat_id,reader_id,started_at,ended_at,status,source,last_gate_out_at) VALUES (1,2,1,DATE_SUB(NOW(), INTERVAL 2 HOUR),NULL,'active','assign',NULL);
INSERT INTO occupancy (id,seat_id,reader_id,started_at,ended_at,status,source,last_gate_out_at) VALUES (2,3,2,DATE_SUB(NOW(), INTERVAL 6 HOUR),NULL,'active','assign',DATE_SUB(NOW(), INTERVAL 5 HOUR));
INSERT INTO occupancy (id,seat_id,reader_id,started_at,ended_at,status,source,last_gate_out_at) VALUES (3,5,3,DATE_SUB(NOW(), INTERVAL 7 HOUR),NULL,'active','assign',DATE_SUB(NOW(), INTERVAL 6 HOUR));
INSERT INTO occupancy (id,seat_id,reader_id,started_at,ended_at,status,source,last_gate_out_at) VALUES (4,9,4,DATE_SUB(NOW(), INTERVAL 9 HOUR),NULL,'active','assign',DATE_SUB(NOW(), INTERVAL 8 HOUR));
INSERT INTO occupancy (id,seat_id,reader_id,started_at,ended_at,status,source,last_gate_out_at) VALUES (5,10,5,DATE_SUB(NOW(), INTERVAL 10 HOUR),DATE_SUB(NOW(), INTERVAL 9 HOUR),'collected','assign',DATE_SUB(NOW(), INTERVAL 9 HOUR));

-- 6. 座位（状态与示例图配合）
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (1,1,1,'A-01','[[0.1699,0.28795],[0.29647,0.30134],[0.30388,0.42969],[0.15564,0.41853]]','free',NULL,NULL,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (2,1,1,'A-02','[[0.31642,0.29241],[0.4447,0.3058],[0.4504,0.43527],[0.31072,0.42411]]','in_use',1,1,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (3,1,1,'A-03','[[0.4732,0.29241],[0.60148,0.3058],[0.60718,0.43527],[0.4675,0.42411]]','left_unreleased',2,2,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (4,1,1,'A-04','[[0.62144,0.29241],[0.74971,0.3058],[0.76112,0.43527],[0.61288,0.42411]]','free',NULL,NULL,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (5,1,1,'A-05','[[0.78107,0.29688],[0.91505,0.3125],[0.93786,0.44085],[0.77252,0.42969]]','suspected',3,3,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (6,1,1,'A-06','[[0.02566,0.6529],[0.20525,0.66964],[0.2081,0.80357],[0.0171,0.78683]]','free',NULL,NULL,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (7,1,1,'A-07','[[0.22235,0.65848],[0.38198,0.67522],[0.38483,0.82031],[0.2138,0.80357]]','no_owner',NULL,NULL,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (8,1,1,'A-08','[[0.40194,0.65848],[0.56727,0.67522],[0.57013,0.82031],[0.39339,0.80357]]','free',NULL,NULL,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (9,1,1,'A-09','[[0.57868,0.65848],[0.74401,0.67522],[0.74971,0.82031],[0.57013,0.80357]]','pending_collection',4,4,0);
INSERT INTO seat (id,area_id,camera_id,code,roi_json,status,current_reader_id,current_occupancy_id,version) VALUES (10,1,1,'A-10','[[0.76112,0.66406],[0.96921,0.6808],[0.97491,0.83705],[0.75257,0.82031]]','collected',5,5,0);

-- 7. 检测（base 空桌 / 3b0p 非空）
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (1,2,1,DATE_SUB(NOW(), INTERVAL 10 MINUTE),'nonempty',0.42,0.93,'demo/images/2b2p.png','demo-hash-A-02','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (2,3,1,DATE_SUB(NOW(), INTERVAL 2 MINUTE),'nonempty',0.42,0.93,'demo/images/2b2p.png','demo-hash-A-03','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (3,5,1,DATE_SUB(NOW(), INTERVAL 5 MINUTE),'nonempty',0.42,0.93,'demo/images/3b0p.png','demo-hash-A-05','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (4,7,1,DATE_SUB(NOW(), INTERVAL 25 MINUTE),'nonempty',0.42,0.93,'demo/images/3b0p.png','demo-hash-A-07','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (5,9,1,DATE_SUB(NOW(), INTERVAL 7 MINUTE),'nonempty',0.42,0.93,'demo/images/3b0p.png','demo-hash-A-09','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (6,10,1,DATE_SUB(NOW(), INTERVAL 9 MINUTE),'nonempty',0.42,0.93,'demo/images/3b0p.png','demo-hash-A-10','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (7,1,1,DATE_SUB(NOW(), INTERVAL 0.16 MINUTE),'empty',0.02,0.93,'demo/images/base.png','demo-hash-A-01','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (8,4,1,DATE_SUB(NOW(), INTERVAL 0.16 MINUTE),'empty',0.02,0.93,'demo/images/base.png','demo-hash-A-04','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (9,6,1,DATE_SUB(NOW(), INTERVAL 0.16 MINUTE),'empty',0.02,0.93,'demo/images/base.png','demo-hash-A-06','0.1');
INSERT INTO detection (id,seat_id,camera_id,captured_at,state,diff_ratio,confidence,evidence_path,evidence_hash,worker_version) VALUES (10,8,1,DATE_SUB(NOW(), INTERVAL 0.16 MINUTE),'empty',0.02,0.93,'demo/images/base.png','demo-hash-A-08','0.1');

-- 8. 清收工单（A-07 无主优先，A-05/A-09 疑似，A-10 已清收）
INSERT INTO locker (id,area_id,code,status,current_ticket_id) VALUES (1,1,'L-01','occupied',4),(2,1,'L-02','free',NULL);
INSERT INTO ticket (id,type,seat_id,occupancy_id,reader_id,status,priority,reason,detected_at,queued_at,collected_at,claimed_at,locker_id,operator_id,evidence_detection_id,notes,version) VALUES (1,'no_owner',7,NULL,NULL,'queued',1,'无绑定且桌面有物品，超过24h缓冲',DATE_SUB(NOW(), INTERVAL 25 HOUR),DATE_SUB(NOW(), INTERVAL 1 HOUR),NULL,NULL,NULL,NULL,4,'桌面3件物品，无人认领',0);
INSERT INTO ticket (id,type,seat_id,occupancy_id,reader_id,status,priority,reason,detected_at,queued_at,collected_at,claimed_at,locker_id,operator_id,evidence_detection_id,notes,version) VALUES (2,'suspected',5,3,3,'queued',2,'出馆6h、桌面非空，超过4h宽限',DATE_SUB(NOW(), INTERVAL 6 HOUR),DATE_SUB(NOW(), INTERVAL 2 HOUR),NULL,NULL,NULL,NULL,3,'读者王五',0);
INSERT INTO ticket (id,type,seat_id,occupancy_id,reader_id,status,priority,reason,detected_at,queued_at,collected_at,claimed_at,locker_id,operator_id,evidence_detection_id,notes,version) VALUES (3,'suspected',9,4,4,'queued',3,'出馆8h、桌面非空，超过4h宽限',DATE_SUB(NOW(), INTERVAL 8 HOUR),DATE_SUB(NOW(), INTERVAL 3 HOUR),NULL,NULL,NULL,NULL,5,'读者赵六',0);
INSERT INTO ticket (id,type,seat_id,occupancy_id,reader_id,status,priority,reason,detected_at,queued_at,collected_at,claimed_at,locker_id,operator_id,evidence_detection_id,notes,version) VALUES (4,'suspected',10,5,5,'collected',4,'出馆9h、桌面非空，已清收',DATE_SUB(NOW(), INTERVAL 9 HOUR),DATE_SUB(NOW(), INTERVAL 4 HOUR),DATE_SUB(NOW(), INTERVAL 2 HOUR),NULL,1,1,6,'已入L-01',1);

-- 9. 通知
INSERT INTO notification (ticket_id,reader_id,channel,recipient,content,status,sent_at) VALUES (4,5,'email','sunqi@example.com','您于近期使用A-010座位，遗留物品已由管理员保管至L-01，请于30天内携带证件认领。','sent',DATE_SUB(NOW(), INTERVAL 2 HOUR));
INSERT INTO notification (ticket_id,reader_id,channel,recipient,content,status) VALUES (2,3,'email','wangwu@example.com','您在A-005座位的物品已进入清收候选，请尽快回馆处理。','pending');
INSERT INTO notification (ticket_id,reader_id,channel,recipient,content,status) VALUES (3,4,'email','zhaoliu@example.com','您在A-009座位的物品已进入清收候选，请尽快回馆处理。','pending');

-- 10. 审计
INSERT INTO audit_log (id,actor_type,actor_id,action,object_type,object_id,before_json,after_json) VALUES (1,'admin',1,'seat.transition','seat',5,'{"status":"left_unreleased"}','{"status":"suspected"}');
INSERT INTO audit_log (id,actor_type,actor_id,action,object_type,object_id,before_json,after_json) VALUES (2,'admin',1,'seat.transition','seat',7,'{"status":"free"}','{"status":"no_owner"}');
INSERT INTO audit_log (id,actor_type,actor_id,action,object_type,object_id,before_json,after_json) VALUES (3,'admin',1,'ticket.collect','ticket',4,'{"status":"queued"}','{"status":"collected"}');
INSERT INTO audit_log (id,actor_type,actor_id,action,object_type,object_id,before_json,after_json) VALUES (4,'system',NULL,'scan.run','camera',1,NULL,'{"seats":10}');

-- 11. 菜单（座位治理 → 座位地图 / 实时视频）
DELETE FROM sys_role_menu WHERE menu_id IN (2000,2001,2002);
DELETE FROM sys_menu WHERE menu_id IN (2000,2001,2002);
INSERT INTO sys_menu (menu_id,menu_name,parent_id,order_num,path,component,is_frame,is_cache,menu_type,visible,status,perms,icon,create_by,create_time,remark) VALUES (2000,'座位治理',0,0,'seat',NULL,1,0,'M','0','0','','tree','admin',SYSDATE(),'座位治理');
INSERT INTO sys_menu (menu_id,menu_name,parent_id,order_num,path,component,is_frame,is_cache,menu_type,visible,status,perms,icon,create_by,create_time,remark) VALUES (2001,'座位地图',2000,1,'index','seat/index',1,0,'C','0','0','seat:map:view','#','admin',SYSDATE(),'座位地图/队列');
INSERT INTO sys_menu (menu_id,menu_name,parent_id,order_num,path,component,is_frame,is_cache,menu_type,visible,status,perms,icon,create_by,create_time,remark) VALUES (2002,'实时视频',2000,2,'video','seat/video',1,0,'C','0','0','seat:video:view','#','admin',SYSDATE(),'实时视频流');
INSERT INTO sys_role_menu (role_id,menu_id) VALUES (1,2000),(1,2001),(1,2002),(2,2000),(2,2001),(2,2002) ON DUPLICATE KEY UPDATE role_id=VALUES(role_id);

SET FOREIGN_KEY_CHECKS = 1;