USE library_lab;

-- Drop old procedures if they already exist
DROP PROCEDURE IF EXISTS lookup_book;
DROP PROCEDURE IF EXISTS book_stock_cursor;
DROP PROCEDURE IF EXISTS change_book_stock;
DROP PROCEDURE IF EXISTS count_by_price_threshold;

-- Task1: Use session variables + SELECT INTO to lookup book by ID

-- Set to an existing book id in your table
SET @book_id = 1;
SET @b_title = NULL, @b_price = NULL, @b_stock = NULL;

SELECT title, price, stock INTO @b_title, @b_price, @b_stock
FROM books
WHERE book_id = @book_id;

SELECT @book_id AS book_id, @b_title AS title, @b_price AS price, @b_stock AS stock;


-- Task2: Stored procedure lookup_book, handle NOT FOUND
DELIMITER //
CREATE PROCEDURE lookup_book(IN p_book_id INT)
BEGIN
    DECLARE v_title VARCHAR(100);
    DECLARE v_price DECIMAL(7,2);
    DECLARE v_stock INT;
    DECLARE v_found BOOLEAN DEFAULT TRUE;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_found = FALSE;

    SELECT title, price, stock INTO v_title, v_price, v_stock
    FROM books WHERE book_id = p_book_id;

    IF v_found THEN
        SELECT p_book_id AS book_id, v_title AS title, v_price AS price, v_stock AS stock;
    ELSE
        SELECT p_book_id AS book_id, 'Book not found' AS message;
    END IF;
END //
DELIMITER ;

-- Test calls for Task2
CALL lookup_book(1);     -- existing book id
CALL lookup_book(9999);  -- non‑existing book id


-- Task3: Cursor: count titles and sum total stock; verify with aggregate functions
DELIMITER //
CREATE PROCEDURE book_stock_cursor()
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE v_stock INT;
    DECLARE total_titles INT DEFAULT 0;
    DECLARE total_copies INT DEFAULT 0;

    DECLARE cur_books CURSOR FOR
        SELECT stock FROM books;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur_books;
    read_loop: LOOP
        FETCH cur_books INTO v_stock;
        IF done THEN
            LEAVE read_loop;
        END IF;
        SET total_titles = total_titles + 1;
        SET total_copies = total_copies + v_stock;
    END LOOP read_loop;
    CLOSE cur_books;

    -- Result computed by cursor
    SELECT total_titles, total_copies;

    -- Cross‑check using MySQL built‑in aggregate functions
    SELECT COUNT(*) AS check_titles, SUM(stock) AS check_copies FROM books;
END //
DELIMITER ;

CALL book_stock_cursor();


-- Task5 : adjust stock with signed delta, forbid negative stock
DELIMITER //
CREATE PROCEDURE change_book_stock(IN p_bid INT, IN delta INT)
BEGIN
    DECLARE curr_stock INT;
    DECLARE new_stock INT;

    SELECT stock INTO curr_stock FROM books WHERE book_id = p_bid;
    SET new_stock = curr_stock + delta;

    IF new_stock >= 0 THEN
        UPDATE books SET stock = new_stock WHERE book_id = p_bid;
    END IF;
END //
DELIMITER ;

-- Test Task5 inside transaction, then rollback
START TRANSACTION;
CALL change_book_stock(1, +5);
SELECT book_id, stock FROM books WHERE book_id = 1;

CALL change_book_stock(1, -1000);
SELECT book_id, stock FROM books WHERE book_id = 1;

ROLLBACK;
SELECT book_id, stock FROM books WHERE book_id = 1;


-- Task6 
DELIMITER //
CREATE PROCEDURE count_by_price_threshold(IN threshold DECIMAL(7,2))
BEGIN
    DECLARE done BOOLEAN DEFAULT FALSE;
    DECLARE v_price DECIMAL(7,2);
    DECLARE count_below INT DEFAULT 0;
    DECLARE count_ge INT DEFAULT 0;

    DECLARE cur_price CURSOR FOR SELECT price FROM books;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur_price;
    price_loop: LOOP
        FETCH cur_price INTO v_price;
        IF done THEN
            LEAVE price_loop;
        END IF;

        IF v_price < threshold THEN
            SET count_below = count_below + 1;
        ELSE
            SET count_ge = count_ge + 1;
        END IF;
    END LOOP price_loop;
    CLOSE cur_price;

    SELECT threshold, count_below AS books_below_threshold, count_ge AS books_ge_threshold;
END //
DELIMITER ;

-- Test Task6 threshold value, use price value present in your books table
CALL count_by_price_threshold(29.99);
