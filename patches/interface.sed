/if(interface && setsockopt(sock, SOL_SOCKET, SO_BINDTODEVICE,/,/^		}/c\
		if (interface && setsockopt(sock, SOL_SOCKET, SO_BINDTODEVICE, interface, strlen(interface)) < 0) {\
			err = errno;\
			close(sock);\
			dropbear_log(LOG_ERR, "Required SO_BINDTODEVICE failed");\
			continue;\
		}
