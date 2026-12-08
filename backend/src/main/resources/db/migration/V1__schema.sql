-- =====================================================================
-- He thong du thau cho nha thau (Siam Brothers) - luoc do CSDL
-- =====================================================================

-- ---------- To chuc, nguoi dung, vai tro ----------
create table department (
  id          bigserial primary key,
  code        varchar(20)  not null unique,
  name        varchar(200) not null,
  head_name   varchar(200),
  note        text,
  active      boolean      not null default true
);

-- data_scope: ALL (tat ca goi) | DEPT (goi cua phong ban minh + goi minh tham gia) | OWN (chi goi minh phu trach / tham gia) | NONE
create table app_role (
  id          bigserial primary key,
  code        varchar(30)  not null unique,
  name        varchar(100) not null,
  description text,
  system      boolean      not null default false,
  data_scope  varchar(10)  not null default 'ALL',
  home_route  varchar(60)  not null default 'tasks',
  sort        int          not null default 0
);

create table app_user (
  id             bigserial primary key,
  username       varchar(60)  not null unique,
  password_hash  varchar(100),
  full_name      varchar(200) not null,
  email          varchar(200),
  phone          varchar(30),
  department_id  bigint references department(id),
  role_id        bigint not null references app_role(id),
  status         varchar(10)  not null default 'ACTIVE',   -- ACTIVE | LOCKED | INACTIVE
  mfa_enabled    boolean      not null default false,
  mfa_secret     varchar(64),
  failed_count   int          not null default 0,
  locked_until   timestamptz,
  last_login_at  timestamptz,
  data_scope     varchar(10),                              -- ghi de pham vi cua vai (null = theo vai)
  must_change_pw boolean      not null default false,
  lang           varchar(5)   not null default 'vi',
  created_at     timestamptz  not null default now(),
  updated_at     timestamptz  not null default now()
);

-- ---------- Phan quyen theo chuc nang (khu / trang) ----------
create table perm_resource (
  code         varchar(40)  primary key,
  grp          varchar(10)  not null,          -- AREA (khu cua ho so goi) | PAGE (trang)
  label        varchar(200) not null,
  hint         text,
  sensitive    boolean      not null default false,
  locked_roles varchar(200) not null default '',  -- ma vai khong duoc cap quyen (khoa cung)
  sort         int          not null default 0
);

create table role_permission (
  role_id       bigint      not null references app_role(id) on delete cascade,
  resource_code varchar(40) not null references perm_resource(code) on delete cascade,
  level         varchar(5)  not null default 'NONE',   -- NONE | VIEW | EDIT
  own_only      boolean     not null default false,    -- chi ap dung voi goi minh phu trach / tham gia
  primary key (role_id, resource_code)
);

-- ---------- Phan quyen theo vung du lieu (loc them) ----------
-- subject_type ROLE | USER ; dimension REGION (vung nuoi) | INVESTOR (chu dau tu) | METHOD (hinh thuc)
create table data_scope_filter (
  id           bigserial primary key,
  subject_type varchar(5)  not null,
  subject_id   bigint      not null,
  dimension    varchar(20) not null,
  value_code   varchar(40) not null,
  unique (subject_type, subject_id, dimension, value_code)
);

-- ---------- Phan quyen theo bao cao ----------
create table report_def (
  code          varchar(30)  primary key,
  name          varchar(200) not null,
  description   text,
  has_sensitive boolean      not null default false,
  sort          int          not null default 0
);

create table role_report (
  role_id     bigint      not null references app_role(id) on delete cascade,
  report_code varchar(30) not null references report_def(code) on delete cascade,
  level       varchar(6)  not null default 'NONE',   -- NONE | VIEW | EXPORT
  primary key (role_id, report_code)
);

-- ---------- Danh muc, cau hinh ----------
create table catalog_item (
  id     bigserial primary key,
  type   varchar(20)  not null,   -- METHOD, INVESTOR, REGION, PRODUCT, COST, REASON, CAP_CATEGORY
  code   varchar(40)  not null,
  name   varchar(300) not null,
  sort   int          not null default 0,
  hidden boolean      not null default false,
  extra  jsonb,
  unique (type, code)
);

create table app_setting (
  key   varchar(60) primary key,
  value jsonb       not null
);

create table approval_rule (
  id          bigserial primary key,
  label       varchar(200) not null,
  min_value   numeric(18,0) not null default 0,
  max_value   numeric(18,0),
  method_code varchar(40),       -- neu co: ap cho moi gia tri cua hinh thuc nay (vd DTQT)
  need_l2     boolean not null default true,
  need_l3     boolean not null default false,
  need_l4     boolean not null default false,
  sort        int not null default 0
);

create table plan_template (
  code        varchar(10)  primary key,
  parent_code varchar(10),
  name        varchar(300) not null,
  stage       int          not null,        -- 0..4 (giai doan tinh han); 9 = PR
  offset_days int,                          -- so ngay truoc ngay ket thuc giai doan
  area        varchar(40)  not null,
  role_code   varchar(30)  not null,
  required    boolean      not null default false,
  depends_on  varchar(200) not null default '',
  sort        int          not null default 0,
  active      boolean      not null default true
);

-- ---------- Goi thau ----------
create table bid (
  id              bigserial primary key,
  code            varchar(20)  not null unique,
  name            varchar(400) not null,
  product_code    varchar(40),
  quantity        int,
  investor_code   varchar(40),
  method_code     varchar(40),
  region_code     varchar(40),
  est_value       numeric(18,0) not null default 0,
  submit_deadline date,
  stage           int     not null default 1,
  sub_status      varchar(20)  not null default 'g1-moi',
  status          varchar(10)  not null default 'DANG',   -- DANG | TRUNG | TRUOT | DONG
  owner_id        bigint references app_user(id),
  department_id   bigint references department(id),
  stage_due       date,
  reason          text,
  screening       jsonb,
  result          jsonb,
  analysis        jsonb,
  plan_confirmed  boolean not null default false,
  created_by      bigint references app_user(id),
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index ix_bid_stage on bid(stage, status);
create index ix_bid_owner on bid(owner_id);

create table bid_stage_log (
  id         bigserial primary key,
  bid_id     bigint not null references bid(id) on delete cascade,
  stage      int not null,
  entered_at timestamptz not null default now(),
  left_at    timestamptz
);

-- GĐT2: 3 the R&D / Nha may / Van tai
create table bid_unit_card (
  id           bigserial primary key,
  bid_id       bigint not null references bid(id) on delete cascade,
  unit         varchar(5) not null,            -- rd | nm | vt
  status       varchar(5) not null default 'CHUA',  -- CHUA | DANG | CHO | CHOT
  assignee_id  bigint references app_user(id),
  requested_at timestamptz,
  requested_by bigint references app_user(id),
  due_date     date,
  sent_at      timestamptz,
  result       jsonb,
  locked_at    timestamptz,
  locked_by    bigint references app_user(id),
  note         text,
  unique (bid_id, unit)
);

-- GĐT3: gia du thau (nhay cam)
create table bid_price (
  bid_id     bigint primary key references bid(id) on delete cascade,
  version    int not null default 1,
  total      numeric(18,0) not null default 0,
  items      jsonb,
  locked     boolean not null default false,
  updated_by bigint references app_user(id),
  updated_at timestamptz not null default now()
);

-- GĐT3: hieu qua kinh doanh (P&L noi bo, nhay cam)
create table bid_cost (
  bid_id        bigint primary key references bid(id) on delete cascade,
  rows          jsonb,
  status        varchar(10) not null default 'DANG',   -- DANG | CHO | XACNHAN
  price_version int,
  explanation   text,
  confirmed_by  bigint references app_user(id),
  confirmed_at  timestamptz,
  updated_at    timestamptz not null default now()
);

-- GĐT4: chuoi duyet
create table bid_approval (
  id            bigserial primary key,
  bid_id        bigint not null references bid(id) on delete cascade,
  round         int not null default 1,
  level         int not null,             -- 2,3,4
  approver_role varchar(30) not null,
  approver_id   bigint references app_user(id),
  status        varchar(10) not null,          -- WAITING | PENDING | APPROVED | RETURNED | SKIPPED
  comment       text,
  created_at    timestamptz not null default now(),
  activated_at  timestamptz,
  acted_at      timestamptz
);
create index ix_appr_bid on bid_approval(bid_id, round);

-- GĐT5: 8 buoc sau thau
create table bid_post_step (
  id        bigserial primary key,
  bid_id    bigint not null references bid(id) on delete cascade,
  step_code varchar(10) not null,
  status    varchar(10) not null default 'TODO',  -- TODO | DOING | DONE
  data      jsonb,
  done_by   bigint references app_user(id),
  done_at   timestamptz,
  unique (bid_id, step_code)
);

-- Ke hoach va phan cong
create table bid_task (
  id          bigserial primary key,
  bid_id      bigint not null references bid(id) on delete cascade,
  code        varchar(10) not null,
  parent_code varchar(10),
  name        varchar(300) not null,
  stage       int not null,
  area        varchar(40) not null,
  role_code   varchar(30) not null,
  assignee_id bigint references app_user(id),
  due_date    date,
  status      varchar(10) not null default 'TODO',   -- TODO | DOING | DONE | BLOCKED | SKIPPED
  required    boolean not null default false,
  depends_on  varchar(200) not null default '',
  note        text,
  done_by     bigint references app_user(id),
  done_at     timestamptz,
  sort        int not null default 0,
  unique (bid_id, code)
);
create index ix_task_assignee on bid_task(assignee_id, status);

create table bid_comment (
  id         bigserial primary key,
  bid_id     bigint not null references bid(id) on delete cascade,
  author_id  bigint not null references app_user(id),
  text       text not null,
  created_at timestamptz not null default now()
);

create table bid_activity (
  id         bigserial primary key,
  bid_id     bigint not null references bid(id) on delete cascade,
  actor_id   bigint references app_user(id),
  action     varchar(60) not null,
  detail     text,
  created_at timestamptz not null default now()
);
create index ix_act_bid on bid_activity(bid_id, created_at desc);

create table bid_file (
  id           bigserial primary key,
  bid_id       bigint not null references bid(id) on delete cascade,
  area         varchar(40) not null,
  file_name    varchar(300) not null,
  content_type varchar(120),
  size_bytes   bigint not null default 0,
  storage_path varchar(500) not null,
  version      int not null default 1,
  uploaded_by  bigint references app_user(id),
  uploaded_at  timestamptz not null default now()
);

-- ---------- Mua hang PR ----------
create table purchase_request (
  id          bigserial primary key,
  code        varchar(30) not null unique,
  bid_id      bigint references bid(id) on delete set null,
  name        varchar(300) not null,
  status      varchar(12) not null default 'NHAP',   -- NHAP | DA_GUI | DA_DUYET | LOI | TU_CHOI
  need_by     date,
  oracle_ref  varchar(60),
  error_msg   text,
  created_by  bigint references app_user(id),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  exported_at timestamptz
);

create table pr_line (
  id          bigserial primary key,
  pr_id       bigint not null references purchase_request(id) on delete cascade,
  line_no     int not null,
  item_code   varchar(60),
  description varchar(300) not null,
  uom         varchar(20),
  quantity    numeric(18,3) not null default 0,
  unit_price  numeric(18,0),
  cost_center varchar(40)
);

-- ---------- Thu vien ----------
create table capability_doc (
  id          bigserial primary key,
  code        varchar(30) not null unique,
  name        varchar(300) not null,
  category    varchar(40) not null,
  issuer      varchar(200),
  issued_at   date,
  expiry_date date,
  note        text,
  file_path   varchar(500),
  updated_by  bigint references app_user(id),
  updated_at  timestamptz not null default now()
);

-- ---------- Thong bao, nhat ky ----------
create table notification (
  id         bigserial primary key,
  user_id    bigint not null references app_user(id) on delete cascade,
  title      varchar(300) not null,
  body       text,
  link       varchar(200),
  tone       varchar(10) not null default 'info',
  is_read    boolean not null default false,
  created_at timestamptz not null default now()
);
create index ix_notif_user on notification(user_id, is_read);

create table audit_log (
  id         bigserial primary key,
  at         timestamptz not null default now(),
  user_id    bigint,
  username   varchar(60),
  role_code  varchar(30),
  kind       varchar(10) not null,   -- SYS | PRICE | PERM | DATA | REPORT
  action     varchar(60) not null,
  target     varchar(300),
  detail     text,
  level      varchar(5) not null default 'INFO',
  ip         varchar(60),
  before_val text,
  after_val  text
);
create index ix_audit_at on audit_log(at desc);
