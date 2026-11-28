#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# browse
export PATH='/home/h4ze404/.local/bin':"$PATH"

# Moscow time zone
export TZ='Europe/Moscow'
