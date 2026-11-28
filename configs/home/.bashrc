#
# ~/.bashrc
#

# Moscow time zone
export TZ='Europe/Moscow'

# NVIDIA shader cache limit (8 GiB)
export __GL_SHADER_DISK_CACHE=1
export __GL_SHADER_DISK_CACHE_SIZE=8589934592

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '

# browse
export PATH='/home/h4ze404/.local/bin':"$PATH"
