;;; SelDimChain.lsp - בחירת שרשרת קווי מידה בלחיצה אחת
;;; פקודות: SELDIMCHAIN / SDC
;;; עובד על קווי מידה ליניאריים ו-Aligned, בכל זווית.
;;; שרשרת = קווי מידה על אותו קו ישר שנוגעים זה בזה ברצף.

;; סבילות ביחידות השרטוט (בשרטוט במטרים: 0.01 = ס"מ אחד)
(setq *sdc:tol* 0.01)   ; כמה מותר לקו מידה לסטות מהקו
;; רווח מותר בין שתי מידות ברצף - נשמר במחשב, משנים בפקודה SDCGAP
(setq *sdc:gap* (cond ((getenv "SDCGap") (atof (getenv "SDCGap"))) (0.01)))

;; האם השכבה גלויה (לא כבויה ולא מוקפאת)
(defun sdc:visible (lay / rec)
  (setq rec (tblsearch "LAYER" lay))
  (and rec
       (zerop (logand 1 (cdr (assoc 70 rec))))
       (> (cdr (assoc 62 rec)) 0)))

;; זווית קו המידה. nil אם זה לא קו מידה ליניארי (רדיוס, זווית וכו')
(defun sdc:dir (d / typ p13 p14)
  (if (= (cdr (assoc 0 d)) "DIMENSION")
    (progn
      (setq typ (logand 7 (cdr (assoc 70 d))))
      (cond
        ((= typ 0) (cond ((cdr (assoc 50 d))) (0.0)))
        ((= typ 1)
         (setq p13 (cdr (assoc 13 d)) p14 (cdr (assoc 14 d)))
         (atan (- (cadr p14) (cadr p13)) (- (car p14) (car p13))))))))

;; מיקום נקודה לאורך הציר שעובר ב-org בזווית a
(defun sdc:along (p org a)
  (+ (* (cos a) (- (car p) (car org)))
     (* (sin a) (- (cadr p) (cadr org)))))

;; מרחק נקודה מהציר
(defun sdc:off (p org a)
  (abs (- (* (cos a) (- (cadr p) (cadr org)))
          (* (sin a) (- (car p) (car org))))))

;; (התחלה סוף) של קו מידה לאורך הציר
(defun sdc:span (d org a / t1 t2)
  (setq t1 (sdc:along (cdr (assoc 13 d)) org a)
        t2 (sdc:along (cdr (assoc 14 d)) org a))
  (list (min t1 t2) (max t1 t2)))

;; מקבל קו מידה ומחזיר selection set של כל השרשרת שלו
(defun sdc:chain (en / d0 a0 org ss i e d a span lo hi cands res changed)
  (setq d0 (entget en)
        a0 (sdc:dir d0))
  (if a0
    (progn
      (setq org  (cdr (assoc 10 d0))
            span (sdc:span d0 org a0)
            lo   (car span)
            hi   (cadr span)
            res  (ssadd en)
            ;; רק מהמרחב/הלייאאוט של קו המידה שנבחר
            ss   (ssget "_X" (list '(0 . "DIMENSION") (assoc 410 d0)))
            i    0)
      (repeat (sslength ss)
        (setq e (ssname ss i)
              d (entget e)
              a (sdc:dir d)
              i (1+ i))
        (if (and a
                 (< (abs (sin (- a a0))) 0.001)
                 (< (sdc:off (cdr (assoc 10 d)) org a0) *sdc:tol*)
                 (sdc:visible (cdr (assoc 8 d))))
          (setq cands (cons (cons e (sdc:span d org a0)) cands))))
      ;; מרחיבים את השרשרת כל עוד נמצא שכן שנוגע בה
      (setq changed T)
      (while changed
        (setq changed nil)
        (foreach c cands
          (if (and (not (ssmemb (car c) res))
                   (<= (cadr c) (+ hi *sdc:gap*))
                   (>= (caddr c) (- lo *sdc:gap*)))
            (setq res     (ssadd (car c) res)
                  lo      (min lo (cadr c))
                  hi      (max hi (caddr c))
                  changed T))))
      res)))

;; מאחד את השרשראות של כל קווי המידה שברשימה
(defun sdc:chains (ens / res ch i)
  (setq res (ssadd))
  (foreach en ens
    (if (and (not (ssmemb en res)) (setq ch (sdc:chain en)))
      (progn
        (setq i 0)
        (repeat (sslength ch)
          (ssadd (ssname ch i) res)
          (setq i (1+ i))))))
  res)

;; אם יש כבר קו מידה מסומן (למשל מתפריט לחצן ימני) - משתמשים בו
(defun c:SELDIMCHAIN ( / pre ens sel res i)
  (if (setq pre (ssget "_I"))
    (progn
      (setq i 0)
      (repeat (sslength pre)
        (setq ens (cons (ssname pre i) ens)
              i   (1+ i)))
      (sssetfirst nil nil))
    (if (setq sel (entsel "\nבחר קו מידה אחד מהשרשרת: "))
      (setq ens (list (car sel)))))
  (cond
    ((not ens) (princ "\nלא נבחר דבר."))
    ((> (sslength (setq res (sdc:chains ens))) 0)
     (sssetfirst nil res)
     (princ (strcat "\nנבחרו " (itoa (sslength res)) " קווי מידה בשרשרת.")))
    (T (princ "\nהאובייקט שנבחר אינו קו מידה ליניארי.")))
  (princ))

(defun c:SDC () (c:SELDIMCHAIN))

(defun c:SDCGAP ( / v)
  (initget 4)
  (if (setq v (getreal (strcat "\nרווח מותר בין שתי מידות, ביחידות השרטוט <" (rtos *sdc:gap* 2 3) ">: ")))
    (progn
      (setq *sdc:gap* v)
      (setenv "SDCGap" (rtos v 2 4))
      (princ "\nנשמר.")))
  (princ))

;; מוסיף את השורה לתפריט הלחצן הימני של קו מידה, אם היא עוד לא שם
(defun sdc:add-menu-row ( / menu item i pos found)
  (vl-load-com)
  (setq menu (vla-item
               (vla-get-menus
                 (vla-item (vla-get-menugroups (vlax-get-acad-object)) "ACAD"))
               "Dimension Objects Menu")
        i    0
        pos  0)
  (repeat (vla-get-count menu)
    (setq item (vla-item menu i))
    (if (= (vla-get-type item) 0)   ; שורה רגילה (לא מפריד ולא תת-תפריט)
      (progn
        (if (wcmatch (strcase (vla-get-macro item)) "*_SDC *")
          (setq found T))
        (if (wcmatch (strcase (vla-get-label item)) "*OVERRIDES*")
          (setq pos (1+ i)))))
    (setq i (1+ i)))
  (if (not found)
    (vla-addmenuitem menu pos "בחר שרשרת מידות" "_SDC ")))

;; במנוע הרקע אין תפריטים - הכשל נבלע בכוונה
(vl-catch-all-apply (function sdc:add-menu-row))

;; ---------- התקנה קבועה ----------
;; מעתיק את הקובץ לתיקיית התוספים של אוטוקאד, ומשם הוא נטען לבד בכל פתיחה

(defun sdc:plugins-dir ()
  (strcat (getenv "APPDATA") "\\Autodesk\\ApplicationPlugins"))

(defun sdc:installed-p ()
  (vl-file-size (strcat (sdc:plugins-dir) "\\SelDimChain.bundle\\PackageContents.xml")))

(defun sdc:install (src / root dst f)
  (setq root (strcat (sdc:plugins-dir) "\\SelDimChain.bundle")
        dst  (strcat root "\\Contents\\SelDimChain.lsp"))
  (vl-mkdir (sdc:plugins-dir))
  (vl-mkdir root)
  (vl-mkdir (strcat root "\\Contents"))
  (if (vl-file-size dst) (vl-file-delete dst))
  (if (and (vl-file-copy src dst)
           (setq f (open (strcat root "\\PackageContents.xml") "w")))
    (progn
      (foreach line
        (list
          "<?xml version=\"1.0\" encoding=\"utf-8\"?>"
          "<ApplicationPackage SchemaVersion=\"1.0\" AutodeskProduct=\"AutoCAD\" ProductType=\"Application\" Name=\"SelDimChain\" AppVersion=\"1.0.0\" ProductCode=\"{7C1B6E0A-5D3F-4B8E-9A41-2F6C8D0E5B93}\">"
          "  <Components>"
          "    <RuntimeRequirements OS=\"Win64\" Platform=\"AutoCAD*\" SeriesMin=\"R20.0\" />"
          "    <ComponentEntry AppName=\"SelDimChain\" ModuleName=\"./Contents/SelDimChain.lsp\" PerDocument=\"True\" />"
          "  </Components>"
          "</ApplicationPackage>")
        (write-line line f))
      (close f)
      T)))

;; התקנה ידנית, אם הקובץ לא נמצא בתיקיית ההורדות
(defun c:SDCINSTALL ( / src)
  (if (setq src (getfiled "בחר את הקובץ SelDimChain.lsp" "" "lsp" 0))
    (if (sdc:install src)
      (princ "\nהתוסף הותקן. מעכשיו הוא נטען לבד.")
      (princ "\nההתקנה נכשלה.")))
  (princ))

;; בטעינה הראשונה (אחרי הורדה) - מתקין את עצמו
;; במחשב המשרד הקובץ נטען מ-acaddoc.lsp (שמגדיר *cadlisp-office*) - שם לא מתקינים תוסף,
;; אחרת נוצר עותק כפול, וההתקנה לוקחת את הגרסה הישנה מתיקיית ההורדות (קרה 16/12/2026).
(defun sdc:auto-install ( / dir files)
  (if (and (not *cadlisp-office*) (not (sdc:installed-p)))
    (progn
      (setq dir   (strcat (getenv "USERPROFILE") "\\Downloads")
            files (vl-directory-files dir "SelDimChain*.lsp" 1))
      (if (and files
               (sdc:install (strcat dir "\\" (last (acad_strlsort files)))))
        (princ "\nהתוסף הותקן. מעכשיו הוא נטען לבד.")))))

(vl-catch-all-apply (function sdc:auto-install))

(princ "\nSelDimChain נטען. הקלד SDC")
(princ)
