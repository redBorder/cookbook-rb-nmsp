cookbook-rb-nmsp CHANGELOG
===============

## 2.2.4

  - Miguel Negrón
    - [085d1cd] Merge pull request #29 from redBorder/improvement/#28026_cookbook_sbom_deps
  - manegron
    - [78ccbbd] Add the cookbook dependencies and the installed packages to the SBOM

## 2.2.3

  - Miguel Negrón
    - [53cec61] Merge pull request #28 from redBorder/improvement/#28023_actions_node24
  - manegron
    - [09dde45] Update the pinned actions to their Node 24 versions

## 2.2.2

  - Miguel Negrón
    - [b2fdf5a] Merge pull request #24 from redBorder/improvement/#27985_pin_ci_tools
  - manegron
    - [3c21c35] Pin the CI tools and restrict the workflow token

## 2.2.1

  - Miguel Negrón
    - [11d017d] Merge pull request #23 from redBorder/feature/sbom
  - manegron
    - [11d017d] Generate the SBOM and the vulnerability report of each release

## 2.2.0

  - Miguel Negrón
    - [df32fe5] Merge pull request #22 from redBorder/improvement/nmsp_keystore_data_bag
  - manegron
    - [df32fe5] Merge pull request #22 from redBorder/improvement/nmsp_keystore_data_bag
    - [c943e66] Read the nmsp keystore from the encrypted item passwords/nmspd-keystore

## 2.1.1

  - Miguel Negrón
    - [5e5f3d2] Merge pull request #21 from redBorder/bugfix/nmsp_keys_before_keystore
  - manegron
    - [5e5f3d2] Merge pull request #21 from redBorder/bugfix/nmsp_keys_before_keystore
    - [99fab63] Make the nmsp keys before copying the keystore in managers

## 2.1.0

  - Miguel Negrón
    - [7fbbafc] Merge pull request #20 from redBorder/improvement/optional_data_bag_items
  - manegron
    - [7fbbafc] Merge pull request #20 from redBorder/improvement/optional_data_bag_items
    - [0dbb9fd] Do not read the passwords data bag in proxies and fix the db_redborder secret

## 2.0.0

  - Miguel Negrón
    - [3b13b70] Merge pull request #19 from redBorder/improvement/#27292_remove_consul
  - manegron
    - [3b13b70] Merge pull request #19 from redBorder/improvement/#27292_remove_consul
    - [d3850be] Remove consul dependencies

## 1.0.0

  - david vhk
    - [552fd39] update config file (#18)

## 0.0.14

  - manegron
    - [3f4e19a] Upload cookbook only if opscode-erchef is active

## 0.0.13

  - Rafael Gomez
    - [7728b30] Load the db_redborder data bag using /etc/chef/encrypted_data_bag_secret file

## 0.0.12

  - jnavarrorb
    - [caaa30e] Remove executable permissions on non-executable files

## 0.0.11

  - nilsver
    - [d474703] remove flush cache

## 0.0.10

  - Miguel Negrón
    - [c5e34ef] Add pre and postun to clean the cookbook
    - [56fbdc6] Improvement/fix lint (#9)
    - [fd30690] Update README.md
    - [0a52290] Update rpm.yml
    - [d958424] Update metadata.rb
  - nilsver
    - [5b93c26] Release 0.0.9
  - Miguel Negrón
    - [56fbdc6] Improvement/fix lint (#9)
    - [fd30690] Update README.md
    - [0a52290] Update rpm.yml
    - [d958424] Update metadata.rb

## 0.0.9

  - Miguel Negrón
    - [56fbdc6] Improvement/fix lint (#9)

0.0.1
-----
[eareyes]
- First code
