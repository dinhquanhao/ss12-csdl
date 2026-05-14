create database if not exists social_network_db;
use social_network_db;

-- 1. khởi tạo các bảng dữ liệu
create table users (
    user_id int auto_increment primary key,
    username varchar(50) not null,
    email varchar(100) not null unique,
    password varchar(255) not null,
    created_at timestamp default current_timestamp
);

create table posts (
    post_id int auto_increment primary key,
    user_id int not null,
    content text not null,
    created_at timestamp default current_timestamp,
    is_deleted boolean default false,
    foreign key (user_id) references users(user_id) on delete cascade
);

create table likes (
    like_id int auto_increment primary key,
    user_id int not null,
    post_id int not null,
    created_at timestamp default current_timestamp,
    unique key unique_user_post_like (user_id, post_id),
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (post_id) references posts(post_id) on delete cascade
);

create table comments (
    comment_id int auto_increment primary key,
    user_id int not null,
    post_id int not null,
    content text not null,
    created_at timestamp default current_timestamp,
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (post_id) references posts(post_id) on delete cascade
);

create table friends (
    friendship_id int auto_increment primary key,
    user_id1 int not null,
    user_id2 int not null,
    status enum('pending', 'accepted', 'blocked') default 'pending',
    created_at timestamp default current_timestamp,
    check (user_id1 < user_id2),
    foreign key (user_id1) references users(user_id) on delete cascade,
    foreign key (user_id2) references users(user_id) on delete cascade
);

create index idx_posts_created_at ON posts(created_at);

-- 2. khởi tạo các khung nhìn (view)
create or replace view view_user_info as
select 
    user_id, 
    username, 
    email, 
    created_at
from users;

create or replace view view_post_statistics as
select 
    p.post_id,
    p.content as post_content,
    u.username as author,
    p.created_at as post_created_at,
    count(distinct l.like_id) as total_likes,
    count(distinct c.comment_id) as total_comments
from posts p
join users u on p.user_id = u.user_id
left join likes l on p.post_id = l.post_id
left join comments c on p.post_id = c.post_id
where p.is_deleted = false
group by p.post_id, p.content, u.username, p.created_at;

-- 3. khởi tạo các thủ tục lưu trữ (stored procedure)
delimiter $$

create procedure sp_add_user(
    in p_username varchar(50),
    in p_password varchar(255),
    in p_email varchar(100)
)
begin
    if exists (select 1 from users where email = p_email) then
        signal sqlstate '45000' 
        set message_text = 'email đã được sử dụng';
    else
        insert into users (username, password, email) 
        values (p_username, p_password, p_email);
    end if;
end$$

create procedure sp_create_post(
    in p_user_id int,
    in p_content text,
    out p_new_post_id int
)
begin
    insert into posts (user_id, content) 
    values (p_user_id, p_content);
    
    set p_new_post_id = last_insert_id();
end$$

create procedure sp_get_friends(
    in p_user_id int,
    in p_limit int,
    in p_offset int
)
begin
    select 
        u.user_id,
        u.username,
        u.email,
        f.status,
        f.created_at as friendship_created_at
    from friends f
    join users u on (f.user_id1 = p_user_id and f.user_id2 = u.user_id) 
                 or (f.user_id2 = p_user_id and f.user_id1 = u.user_id)
    where f.status = 'accepted'
    order by u.username asc
    limit p_limit offset p_offset;
end$$

delimiter ;

-- 4. chèn dữ liệu giả lập và kiểm thử hệ thống
call sp_add_user('nguyenvana', 'hashed_pwd_1', 'ana@gmail.com');
call sp_add_user('tranthib', 'hashed_pwd_2', 'thib@gmail.com');
call sp_add_user('levan_c', 'hashed_pwd_3', 'levanc@gmail.com');

set @post_id1 = 0;
set @post_id2 = 0;
set @post_id3 = 0;

call sp_create_post(1, 'hôm nay là một ngày tuyệt vời để học c++ và sql!', @post_id1);
call sp_create_post(2, 'có ai chơi game wuthering waves hay minecraft không?', @post_id2);
call sp_create_post(3, 'dự án cơ sở dữ liệu social network mini hoàn thành xuất sắc.', @post_id3);

insert into friends (user_id1, user_id2, status) values 
(1, 2, 'accepted'), 
(1, 3, 'accepted'), 
(2, 3, 'pending');

insert into likes (user_id, post_id) values 
(2, @post_id1), 
(3, @post_id1), 
(1, @post_id2);

insert into comments (user_id, post_id, content) values 
(2, @post_id1, 'đúng vậy, sql rất thú vị!'),
(3, @post_id1, 'chúc mừng bạn nhé.'),
(1, @post_id2, 'có mình nè, lập team chơi chung đi!');

-- 5. các câu lệnh kiểm tra dữ liệu
select * from view_user_info;
select * from view_post_statistics;
call sp_get_friends(1, 10, 0);

-- thử nghiệm chức năng xóa mềm
update posts set is_deleted = true where post_id = @post_id1;
select * from view_post_statistics;