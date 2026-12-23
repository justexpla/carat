from carat import wait_until


def test_from_a_command(carat):
    carat.start_notification_daemon()
    carat.start()
    notify = r"printf '\033]777;notify;%s;%s\007'"
    # The terminal in front needs none. Then a command that ends while the terminal is hidden.
    carat.type(f"{notify} Seen Here; sleep 3; {notify} Build Done\n")
    carat.key("F12")
    carat.wait_hidden()
    wait_until(carat.notifications, "a notification is shown")
    assert carat.notifications() == [["Build", "Done"]]
    # A click on it brings the terminal back.
    carat.click_notification()
    carat.wait_shown()


def test_button_in_the_settings(carat):
    carat.start_notification_daemon()
    carat.start()
    carat.open_settings("Notifications")
    carat.click("Test notification", "Settings")
    wait_until(lambda: carat.notifications() == [["carat", "Notifications work"]], "it is shown")
