CREATE DATABASE mini_social_network;
USE mini_social_network;

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
) ENGINE=InnoDB;

CREATE TABLE friends (
    friendship_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    friend_id INT,
    status VARCHAR(20) CHECK (status IN ('pending', 'accepted')),
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (friend_id) REFERENCES users(user_id),
    UNIQUE ( (LEAST(user_id, friend_id)), (GREATEST(user_id, friend_id)) ),
    CHECK (user_id != friend_id)
) ENGINE=InnoDB;

CREATE TABLE likes (
    like_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    FOREIGN KEY (post_id) REFERENCES posts(post_id) ON DELETE CASCADE,
    UNIQUE (user_id, post_id)
) ENGINE=InnoDB;

CREATE TRIGGER after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
UPDATE posts SET like_count = like_count + 1 WHERE post_id = NEW.post_id;

CREATE TRIGGER after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
UPDATE posts SET like_count = like_count - 1 WHERE post_id = OLD.post_id;

CREATE TRIGGER after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
UPDATE posts SET comment_count = comment_count + 1 WHERE post_id = NEW.post_id;

CREATE TRIGGER after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
UPDATE posts SET comment_count = comment_count - 1 WHERE post_id = OLD.post_id;

ALTER TABLE posts ADD FULLTEXT(content);

DELIMITER //

CREATE PROCEDURE register_user (
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    INSERT INTO users (username, password, email)
    VALUES (p_username, p_password, p_email);
END //

CREATE PROCEDURE create_post (
    IN p_user_id INT,
    IN p_content TEXT
)
BEGIN
    INSERT INTO posts (user_id, content)
    VALUES (p_user_id, p_content);
END //

CREATE PROCEDURE handle_friend_request (
    IN p_friendship_id INT,
    IN p_action VARCHAR(10)
)
BEGIN
    IF p_action = 'accept' THEN
        UPDATE friends SET status = 'accepted' WHERE friendship_id = p_friendship_id;
    ELSEIF p_action = 'reject' THEN
        DELETE FROM friends WHERE friendship_id = p_friendship_id;
    END IF;
END //

CREATE PROCEDURE delete_user (
    IN p_user_id INT
)
BEGIN
    DECLARE exit handler for sqlexception
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;
    DELETE FROM friends WHERE user_id = p_user_id OR friend_id = p_user_id;
    DELETE FROM likes WHERE user_id = p_user_id;
    DELETE FROM comments WHERE user_id = p_user_id;
    DELETE FROM posts WHERE user_id = p_user_id;
    DELETE FROM users WHERE user_id = p_user_id;
    COMMIT;
END //

CREATE PROCEDURE recommend_friends (
    IN p_user_id INT
)
BEGIN
    WITH user_friends AS (
        SELECT friend_id AS f_id FROM friends WHERE user_id = p_user_id AND status = 'accepted'
        UNION
        SELECT user_id AS f_id FROM friends WHERE friend_id = p_user_id AND status = 'accepted'
    )
    SELECT DISTINCT u.user_id, u.username
    FROM friends f
    JOIN users u ON (f.user_id = u.user_id OR f.friend_id = u.user_id)
    WHERE (f.user_id IN (SELECT f_id FROM user_friends) OR f.friend_id IN (SELECT f_id FROM user_friends))
      AND u.user_id != p_user_id
      AND u.user_id NOT IN (SELECT f_id FROM user_friends)
      AND f.status = 'accepted';
END //

DELIMITER ;

CREATE VIEW user_profiles AS
SELECT user_id, username, email, created_at
FROM users;

CREATE VIEW user_activity_report AS
SELECT 
    u.user_id, 
    u.username,
    COUNT(DISTINCT p.post_id) AS total_posts,
    COALESCE(SUM(p.like_count), 0) AS total_received_likes,
    COALESCE(SUM(p.comment_count), 0) AS total_received_comments
FROM users u
LEFT JOIN posts p ON u.user_id = p.user_id
GROUP BY u.user_id, u.username;