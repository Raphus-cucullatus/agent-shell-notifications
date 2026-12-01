;;; agent-shell-notifications-terminal-notifier.el --- macOS notifications -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Fan Yang

;; This package is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation; either version 3, or (at your option)
;; any later version.

;;; Commentary:

;; macOS backend using terminal-notifier.  Notifications can be replaced
;; and dismissed by group ID.  Clicking activates Emacs without selecting
;; a shell buffer.  Display duration and appearance are controlled by macOS;
;; :app-icon, :timeout, :actions, and :on-action are ignored.

;;; Code:

(require 'cl-lib)
(require 'subr-x)

(defcustom agent-shell-notifications-terminal-notifier-command "terminal-notifier"
  "Executable name or absolute path of terminal-notifier."
  :type 'string
  :group 'agent-shell-notifications)

(defcustom agent-shell-notifications-terminal-notifier-activate "org.gnu.Emacs"
  "Application bundle identifier to activate when a notification is clicked.
Set to nil to leave the click behavior to macOS."
  :type '(choice (const :tag "Default click behavior" nil) string)
  :group 'agent-shell-notifications)

(defvar agent-shell-notifications--terminal-notifier-counter 0
  "Counter for unique notification group IDs in this Emacs process.")

(defun agent-shell-notifications--call-terminal-notifier (&rest args)
  "Run terminal-notifier with ARGS, signaling an error on failure."
  (let ((program
         (executable-find agent-shell-notifications-terminal-notifier-command)))
    (unless program
      (error "Cannot find terminal-notifier: %s"
             agent-shell-notifications-terminal-notifier-command))
    (with-temp-buffer
      (let ((status (apply #'call-process program nil '(t t) nil args)))
        (unless (equal status 0)
          (error "terminal-notifier failed (%s): %s"
                 status (string-trim (buffer-string))))))))

(defun agent-shell-notifications--send-terminal-notifier (plist)
  "Send notification PLIST and return its terminal-notifier group ID.
Reuse :replaces-id when it is a string; otherwise allocate a new ID."
  (when-let* ((title (plist-get plist :title)))
    (let* ((previous-id (plist-get plist :replaces-id))
           (id (if (stringp previous-id)
                   previous-id
                 (format "agent-shell-%s-%s" (emacs-pid)
                         (cl-incf agent-shell-notifications--terminal-notifier-counter))))
           (args (list "-title" title
                       "-message" (or (plist-get plist :body) "")
                       "-group" id)))
      (when agent-shell-notifications-terminal-notifier-activate
        (setq args (append args
                           (list "-activate"
                                 agent-shell-notifications-terminal-notifier-activate))))
      (apply #'agent-shell-notifications--call-terminal-notifier args)
      id)))

(defun agent-shell-notifications--close-terminal-notifier (id)
  "Dismiss the terminal-notifier notification with group ID.
Ignore non-string IDs left by a previously active provider."
  (when (stringp id)
    (agent-shell-notifications--call-terminal-notifier "-remove" id)))

(defun agent-shell-notifications-terminal-notifier-setup ()
  "Configure agent-shell-notifications to use terminal-notifier."
  (setq agent-shell-notifications-transform-timeout-function #'identity)
  (setq agent-shell-notifications-transform-function #'identity)
  (setq agent-shell-notifications-send-function
        #'agent-shell-notifications--send-terminal-notifier)
  (setq agent-shell-notifications-close-function
        #'agent-shell-notifications--close-terminal-notifier))

(agent-shell-notifications-terminal-notifier-setup)

(provide 'agent-shell-notifications-terminal-notifier)

;;; agent-shell-notifications-terminal-notifier.el ends here
